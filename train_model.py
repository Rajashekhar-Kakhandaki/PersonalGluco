"""
PersonalGluco-AI: Model Training & Clinical Evaluation Pipeline
Trains lightweight regressors (Wearable PPG + Temp + Motion) to predict glucose
Evaluates with clinical metrics: MAE, RMSE, MARD (%), Pearson r, and Clarke Error Grid.
"""

import os
import tempfile
os.environ["MPLCONFIGDIR"] = tempfile.gettempdir()
import pickle
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from scipy.stats import pearsonr
from sklearn.linear_model import Ridge, ElasticNet
from sklearn.ensemble import RandomForestRegressor, GradientBoostingRegressor
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import mean_absolute_error, mean_squared_error

def clarke_error_grid(ref_values, pred_values):
    """
    Computes percentage of points in Clarke Error Grid zones (A, B, C, D, E).
    Reference: Clarke et al., Diabetes Care 1987.
    """
    ref = np.asarray(ref_values, dtype=np.float64)
    pred = np.asarray(pred_values, dtype=np.float64)
    n = len(ref)
    
    zone_a = 0
    zone_b = 0
    zone_c = 0
    zone_d = 0
    zone_e = 0
    
    for y, y_hat in zip(ref, pred):
        # Zone A: within 20% of reference or both <= 70 mg/dL
        if (y <= 70 and y_hat <= 70) or (abs(y_hat - y) <= 0.20 * y):
            zone_a += 1
        # Zone E: Extreme errors (opposite treatment)
        elif (y >= 180 and y_hat <= 70) or (y <= 70 and y_hat >= 180):
            zone_e += 1
        # Zone C: Overcorrecting errors (leads to unnecessary treatment)
        elif (y >= 70 and y <= 290 and y_hat >= y + 110) or (y >= 130 and y <= 180 and y_hat <= (7/5)*y - 182):
            zone_c += 1
        # Zone D: Dangerous failure to detect
        elif (y <= 70 and y_hat > 70 and y_hat <= 180) or (y >= 240 and y_hat >= 70 and y_hat <= 180):
            zone_d += 1
        else:
            # Zone B: Benign errors (treatment decision not clinically harmful)
            zone_b += 1
            
    return {
        "Zone_A_%": round(zone_a / n * 100, 2),
        "Zone_B_%": round(zone_b / n * 100, 2),
        "Zone_A+B_%": round((zone_a + zone_b) / n * 100, 2),
        "Zone_C_%": round(zone_c / n * 100, 2),
        "Zone_D_%": round(zone_d / n * 100, 2),
        "Zone_E_%": round(zone_e / n * 100, 2),
    }

def calculate_mard(y_true, y_pred):
    """Mean Absolute Relative Difference (%)"""
    return float(np.mean(np.abs(y_pred - y_true) / y_true) * 100)

def main():
    features_csv = "dataset/extracted_features/features_c1s01.csv"
    if not os.path.exists(features_csv):
        print(f"Features file {features_csv} not found! Please run extract_wearable_features.py first.")
        return

    df = pd.read_csv(features_csv)
    df["timestamp"] = pd.to_datetime(df["timestamp"])
    df = df.sort_values("timestamp").reset_index(drop=True)
    
    print(f"Loaded {len(df)} samples from {features_csv}")
    
    # -------------------------------------------------------------
    # 1. Feature Selection (Wearable-Compatible Set)
    # -------------------------------------------------------------
    # Only features measurable on an ESP32 wearable (PPG + Temp + Motion)
    wearable_features = [
        "ppg_mean", "ppg_std", "ppg_skew", "ppg_kurtosis", "ppg_energy",
        "ppg_hr", "ppg_ibi_mean", "ppg_sdnn", "ppg_rmssd", 
        "ppg_pulse_amp_mean", "ppg_pulse_amp_std",
        "temp_mean", "temp_std", "temp_min", "temp_max", "temp_range", "temp_slope",
        "acc_mean", "acc_std", "acc_max", "sqi_motion"
    ]
    
    # Drop rows with any NaN in the selected feature set
    df_clean = df.dropna(subset=wearable_features + ["glucose"]).copy()
    print(f"Clean samples after feature check: {len(df_clean)}")
    
    # Optional: Filter out severe motion artifact samples for cleaner resting evaluation
    # High motion distorts optical signals (SQI < 0.1)
    df_clean["is_reliable"] = df_clean["sqi_motion"] >= 0.05
    print(f"Reliable (motion-filtered) samples: {df_clean['is_reliable'].sum()} / {len(df_clean)}")

    X = df_clean[wearable_features].values
    y = df_clean["glucose"].values
    
    # -------------------------------------------------------------
    # 2. Chronological Train / Test Split (Simulating Calibration)
    # -------------------------------------------------------------
    # Train on first 75% of days (~7 days)
    # Test on remaining 25% of days (~2.4 unseen future days)
    split_idx = int(len(df_clean) * 0.75)
    
    X_train, X_test = X[:split_idx], X[split_idx:]
    y_train, y_test = y[:split_idx], y[split_idx:]
    test_timestamps = df_clean["timestamp"].values[split_idx:]
    test_sqi = df_clean["sqi_motion"].values[split_idx:]
    
    print(f"\nChronological Split:")
    print(f"  Training Set (Calibration): {len(X_train)} samples (Days 1 to ~7)")
    print(f"  Testing Set  (Inference)  : {len(X_test)} samples (Future unseen days)")

    # Normalize features
    scaler = StandardScaler()
    X_train_scaled = scaler.fit_transform(X_train)
    X_test_scaled = scaler.transform(X_test)

    # -------------------------------------------------------------
    # 3. Model Training & Comparison
    # -------------------------------------------------------------
    models = {
        "Ridge Regression (Ultra-Light Linear)": Ridge(alpha=10.0),
        "ElasticNet (Sparsity Regularized)": ElasticNet(alpha=0.5, l1_ratio=0.5),
        "Random Forest (Nonlinear Ensemble)": RandomForestRegressor(n_estimators=100, max_depth=8, random_state=42),
        "Gradient Boosting (Boosted Trees)": GradientBoostingRegressor(n_estimators=100, max_depth=4, learning_rate=0.05, random_state=42)
    }

    results = []
    best_model_name = None
    best_mard = 999.0
    best_model_obj = None
    best_preds = None

    print("\n" + "="*70)
    print(" MODEL PERFORMANCE EVALUATION (CLINICAL GLUCOSE METRICS)")
    print("="*70)

    for name, model in models.items():
        model.fit(X_train_scaled, y_train)
        y_pred = model.predict(X_test_scaled)
        
        # Clip physiologically (glucose rarely drops below 40 or exceeds 400)
        y_pred = np.clip(y_pred, 40.0, 350.0)
        
        mae = mean_absolute_error(y_test, y_pred)
        rmse = np.sqrt(mean_squared_error(y_test, y_pred))
        mard = calculate_mard(y_test, y_pred)
        r, _ = pearsonr(y_test, y_pred)
        ceg = clarke_error_grid(y_test, y_pred)
        
        results.append({
            "Model": name,
            "MAE (mg/dL)": round(mae, 2),
            "RMSE (mg/dL)": round(rmse, 2),
            "MARD (%)": round(mard, 2),
            "Pearson r": round(r, 3),
            "Clarke Zone A (%)": ceg["Zone_A_%"],
            "Clarke Zone B (%)": ceg["Zone_B_%"],
            "Clarke A+B (Clinically Safe %)": ceg["Zone_A+B_%"]
        })
        
        print(f"\n[{name}]")
        print(f"  MAE: {mae:.2f} mg/dL | RMSE: {rmse:.2f} mg/dL | MARD: {mard:.2f}% | Correlation r: {r:.3f}")
        print(f"  Clarke Error Grid: Zone A: {ceg['Zone_A_%']}% | Zone B: {ceg['Zone_B_%']}% | Safe (A+B): {ceg['Zone_A+B_%']}%")
        
        if mard < best_mard:
            best_mard = mard
            best_model_name = name
            best_model_obj = model
            best_preds = y_pred

    results_df = pd.DataFrame(results)
    
    # -------------------------------------------------------------
    # 4. Save Best Model and Scaler for App / Hardware
    # -------------------------------------------------------------
    artifacts_dir = "models"
    os.makedirs(artifacts_dir, exist_ok=True)
    model_path = os.path.join(artifacts_dir, "personalg_best_model.pkl")
    
    with open(model_path, "wb") as f:
        pickle.dump({
            "model_name": best_model_name,
            "model": best_model_obj,
            "scaler": scaler,
            "features": wearable_features
        }, f)
        
    print(f"\n-> Saved best model ({best_model_name}) to: {model_path}")

    # -------------------------------------------------------------
    # 5. Plot Continuous Glucose Curve (Actual vs Predicted)
    # -------------------------------------------------------------
    plt.figure(figsize=(14, 5))
    plt.plot(test_timestamps[:300], y_test[:300], label="True CGM Glucose (mg/dL)", color="black", lw=2)
    plt.plot(test_timestamps[:300], best_preds[:300], label=f"Estimated ({best_model_name})", color="crimson", lw=1.8, linestyle="--")
    plt.axhline(70, color="orange", linestyle=":", label="Hypoglycemia Threshold (70 mg/dL)")
    plt.axhline(180, color="purple", linestyle=":", label="Hyperglycemia Threshold (180 mg/dL)")
    plt.fill_between(test_timestamps[:300], 70, 180, color="green", alpha=0.08, label="Target Range (70-180 mg/dL)")
    plt.title(f"PersonalGluco-AI: Continuous Glucose Tracking ({best_model_name})\nMARD: {best_mard:.2f}% | MAE: {mean_absolute_error(y_test, best_preds):.2f} mg/dL")
    plt.xlabel("Time")
    plt.ylabel("Blood Glucose (mg/dL)")
    plt.legend(loc="upper right", framealpha=0.9)
    plt.grid(True, alpha=0.3)
    plt.tight_layout()
    
    plot_path = "glucose_prediction_evaluation.png"
    plt.savefig(plot_path, dpi=200)
    print(f"-> Saved evaluation tracking plot to: {plot_path}")

if __name__ == "__main__":
    main()
