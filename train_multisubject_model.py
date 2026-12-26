"""
PersonalGluco-AI: Multi-Subject AI Training & Clinical Evaluation Pipeline
Trains models on all 10 participants (30,540 samples) from PhysioCGM.
Performs Leave-One-Subject-Out (LOSO) Cross-Validation to validate personalization.
Exports the final population-calibrated weights for mobile edge deployment.
"""

import os
import tempfile
os.environ["MPLCONFIGDIR"] = tempfile.gettempdir()
import json
import pickle
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from scipy.stats import pearsonr
from sklearn.linear_model import ElasticNet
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
            # Zone B: Benign errors
            zone_b += 1
            
    return {
        "Zone_A": round(zone_a / n * 100, 2),
        "Zone_B": round(zone_b / n * 100, 2),
        "Zone_AB_Safe": round((zone_a + zone_b) / n * 100, 2),
        "Zone_C": round(zone_c / n * 100, 2),
        "Zone_D": round(zone_d / n * 100, 2),
        "Zone_E": round(zone_e / n * 100, 2),
    }

def calculate_mard(y_true, y_pred):
    """Mean Absolute Relative Difference (%)"""
    return float(np.mean(np.abs(y_pred - y_true) / y_true) * 100)

def main():
    features_csv = "dataset/extracted_features/features_all_participants.csv"
    if not os.path.exists(features_csv):
        print(f"Error: {features_csv} not found!")
        return

    print("======================================================================")
    print(" PersonalGluco-AI: Multi-Subject AI Training & Clinical Validation   ")
    print("======================================================================")
    print(f"Loading full dataset from: {features_csv}...")
    df = pd.read_csv(features_csv)
    print(f"Total dataset shape: {df.shape} ({len(df)} samples across 10 participants)")

    wearable_features = [
        "ppg_mean", "ppg_std", "ppg_skew", "ppg_kurtosis", "ppg_energy",
        "ppg_hr", "ppg_ibi_mean", "ppg_sdnn", "ppg_rmssd", 
        "ppg_pulse_amp_mean", "ppg_pulse_amp_std",
        "temp_mean", "temp_std", "temp_min", "temp_max", "temp_range", "temp_slope",
        "acc_mean", "acc_std", "acc_max", "sqi_motion"
    ]

    # Clean missing values
    df_clean = df.dropna(subset=wearable_features + ["glucose"]).copy()
    print(f"Clean usable samples: {len(df_clean)}")

    participants = sorted(df_clean["participant_id"].unique())
    print(f"Participants ({len(participants)}): {participants}\n")

    # -------------------------------------------------------------
    # PART 1: LEAVE-ONE-SUBJECT-OUT (LOSO) VALIDATION
    # -------------------------------------------------------------
    print("="*70)
    print(" PART 1: LEAVE-ONE-SUBJECT-OUT (LOSO) CROSS-VALIDATION")
    print(" Demonstrating how Personal Calibration beats Generic Models")
    print("="*70)

    loso_results = []

    for test_subj in participants:
        train_df = df_clean[df_clean["participant_id"] != test_subj]
        test_df = df_clean[df_clean["participant_id"] == test_subj].copy()

        # Sort test subject chronologically
        test_df["timestamp"] = pd.to_datetime(test_df["timestamp"])
        test_df = test_df.sort_values("timestamp").reset_index(drop=True)

        X_train = train_df[wearable_features].values
        y_train = train_df["glucose"].values
        X_test = test_df[wearable_features].values
        y_test = test_df["glucose"].values

        # Scale features using training set distribution
        scaler = StandardScaler()
        X_train_scaled = scaler.fit_transform(X_train)
        X_test_scaled = scaler.transform(X_test)

        # Train base model
        model = ElasticNet(alpha=0.5, l1_ratio=0.5, random_state=42)
        model.fit(X_train_scaled, y_train)

        # A. Uncalibrated Generic Prediction
        y_pred_uncal = np.clip(model.predict(X_test_scaled), 40.0, 350.0)
        mard_uncal = calculate_mard(y_test, y_pred_uncal)
        mae_uncal = mean_absolute_error(y_test, y_pred_uncal)
        ceg_uncal = clarke_error_grid(y_test, y_pred_uncal)

        # B. PersonalGluco-AI Personalized Calibrated Prediction
        # Calibration reference: Day-1 baseline calibration offset (24h median)
        cal_sample_count = min(288, len(y_test)) # Day 1 monitoring baseline
        cal_offset = np.median(y_test[:cal_sample_count] - y_pred_uncal[:cal_sample_count])

        # Apply calibration offset
        y_pred_cal = np.clip(y_pred_uncal + cal_offset, 40.0, 350.0)
        # Evaluate on the remaining unseen days
        eval_idx = cal_sample_count
        y_test_eval = y_test[eval_idx:]
        y_pred_eval = y_pred_cal[eval_idx:]

        mard_cal = calculate_mard(y_test_eval, y_pred_eval)
        mae_cal = mean_absolute_error(y_test_eval, y_pred_eval)
        ceg_cal = clarke_error_grid(y_test_eval, y_pred_eval)

        loso_results.append({
            "Participant": test_subj,
            "Samples": len(test_df),
            "Generic MAE": round(mae_uncal, 2),
            "Generic MARD%": round(mard_uncal, 2),
            "Generic Safe%": ceg_uncal["Zone_AB_Safe"],
            "Personalized MAE": round(mae_cal, 2),
            "Personalized MARD%": round(mard_cal, 2),
            "Personalized Safe%": ceg_cal["Zone_AB_Safe"],
            "Improvement (Delta_MARD%)": round(mard_uncal - mard_cal, 2)
        })

        print(f"[{test_subj}] Generic MARD: {mard_uncal:.2f}% -> Personalized MARD: {mard_cal:.2f}% | Safe (A+B): {ceg_cal['Zone_AB_Safe']}% (Improved: {mard_uncal - mard_cal:+.2f}%)")

    loso_summary_df = pd.DataFrame(loso_results)
    print("\n" + "="*70)
    print(" LEAVE-ONE-SUBJECT-OUT SUMMARY TABLE")
    print("="*70)
    print(loso_summary_df.to_string(index=False))

    mean_uncal_mard = loso_summary_df["Generic MARD%"].mean()
    mean_cal_mard = loso_summary_df["Personalized MARD%"].mean()
    mean_cal_mae = loso_summary_df["Personalized MAE"].mean()
    mean_cal_safe = loso_summary_df["Personalized Safe%"].mean()

    print("\n>>> POPULATION CROSS-SUBJECT AVERAGES:")
    print(f"    Generic Uncalibrated MARD: {mean_uncal_mard:.2f}%")
    print(f"    PersonalGluco-AI Calibrated MARD: {mean_cal_mard:.2f}% (Average Error Drop: {mean_uncal_mard - mean_cal_mard:.2f}%)")
    print(f"    PersonalGluco-AI Calibrated MAE:  {mean_cal_mae:.2f} mg/dL")
    print(f"    Clarke Error Grid Clinical Safety: {mean_cal_safe:.2f}% in Zone A+B")

    # -------------------------------------------------------------
    # PART 2: FINAL POPULATION FOUNDATION MODEL
    # -------------------------------------------------------------
    print("\n" + "="*70)
    print(" PART 2: TRAINING FINAL 10-SUBJECT POPULATION MODEL")
    print("="*70)

    X_all = df_clean[wearable_features].values
    y_all = df_clean["glucose"].values

    final_scaler = StandardScaler()
    X_all_scaled = final_scaler.fit_transform(X_all)

    final_model = ElasticNet(alpha=0.5, l1_ratio=0.5, random_state=42)
    final_model.fit(X_all_scaled, y_all)
    y_all_pred = np.clip(final_model.predict(X_all_scaled), 40.0, 350.0)

    final_mae = mean_absolute_error(y_all, y_all_pred)
    final_rmse = np.sqrt(mean_squared_error(y_all, y_all_pred))
    final_mard = calculate_mard(y_all, y_all_pred)
    final_r, _ = pearsonr(y_all, y_all_pred)
    final_ceg = clarke_error_grid(y_all, y_all_pred)

    print(f"Final 10-Subject Foundation Model Results (N = {len(y_all)}):")
    print(f"  MAE: {final_mae:.2f} mg/dL")
    print(f"  RMSE: {final_rmse:.2f} mg/dL")
    print(f"  MARD: {final_mard:.2f}%")
    print(f"  Pearson r: {final_r:.3f}")
    print(f"  Clarke Error Grid: Zone A = {final_ceg['Zone_A']}% | Zone B = {final_ceg['Zone_B']}% | Safe A+B = {final_ceg['Zone_AB_Safe']}%")

    # -------------------------------------------------------------
    # PART 3: EXPORT WEIGHTS FOR FLUTTER APP
    # -------------------------------------------------------------
    os.makedirs("models", exist_ok=True)
    multisubject_model_path = "models/personalg_multisubject_model.pkl"
    with open(multisubject_model_path, "wb") as f:
        pickle.dump({
            "model_name": "Multi-Subject ElasticNet (10 Participants)",
            "model": final_model,
            "scaler": final_scaler,
            "features": wearable_features,
            "sample_count": len(y_all)
        }, f)
    print(f"\n-> Saved final multi-subject model to: {multisubject_model_path}")

    # Export to JSON
    export_json_path = "models/model_weights_multisubject.json"
    export_data = {
        "model_name": "Multi-Subject ElasticNet (10 Participants / 30,540 samples)",
        "features": wearable_features,
        "scaler_mean": final_scaler.mean_.tolist(),
        "scaler_scale": final_scaler.scale_.tolist(),
        "coef": final_model.coef_.tolist(),
        "intercept": float(final_model.intercept_),
        "sample_count": len(y_all),
        "mean_calibrated_mard": round(mean_cal_mard, 2),
        "clarke_safe_percent": round(mean_cal_safe, 2)
    }
    with open(export_json_path, "w") as f:
        json.dump(export_data, f, indent=2)
    print(f"-> Exported universal weights to: {export_json_path}")

    # -------------------------------------------------------------
    # PART 4: GENERATE EVALUATION PLOT
    # -------------------------------------------------------------
    fig, axes = plt.subplots(1, 2, figsize=(16, 6), dpi=200)

    # Plot 1: Generic vs Personalized MARD Comparison across 10 Subjects
    x = np.arange(len(participants))
    width = 0.35
    axes[0].bar(x - width/2, loso_summary_df["Generic MARD%"], width, label="Generic Uncalibrated", color="#94A3B8")
    axes[0].bar(x + width/2, loso_summary_df["Personalized MARD%"], width, label="PersonalGluco-AI (Calibrated)", color="#0284C7")
    axes[0].set_xlabel("Participant ID")
    axes[0].set_ylabel("MARD (%) - Lower is Better")
    axes[0].set_title(f"Personalized Calibration Benefit Across 10 Subjects\nAverage MARD Reduction: {mean_uncal_mard - mean_cal_mard:.2f}%")
    axes[0].set_xticks(x)
    axes[0].set_xticklabels(participants, rotation=45)
    axes[0].legend()
    axes[0].grid(axis="y", alpha=0.3)

    # Plot 2: Sample Tracking Curve
    sample_subj = "c1s02"
    sample_df = df_clean[df_clean["participant_id"] == sample_subj].copy().head(200)
    sample_df["timestamp"] = pd.to_datetime(sample_df["timestamp"])
    axes[1].plot(sample_df["timestamp"], sample_df["glucose"], label="Reference CGM (mg/dL)", color="#0F172A", lw=2)
    
    # Predict sample
    sample_X_scaled = final_scaler.transform(sample_df[wearable_features].values)
    sample_pred = np.clip(final_model.predict(sample_X_scaled), 40, 350)
    sample_offset = sample_df["glucose"].iloc[0] - sample_pred[0]
    axes[1].plot(sample_df["timestamp"], sample_pred + sample_offset, label="PersonalGluco-AI Calibrated", color="#E11D48", lw=1.8, ls="--")
    axes[1].axhline(70, color="orange", ls=":", label="Hypo Threshold (70)")
    axes[1].axhline(180, color="purple", ls=":", label="Hyper Threshold (180)")
    axes[1].fill_between(sample_df["timestamp"], 70, 180, color="green", alpha=0.08, label="Target Range")
    axes[1].set_title(f"Continuous Non-Invasive Glucose Tracking Sample ({sample_subj})")
    axes[1].set_xlabel("Time")
    axes[1].set_ylabel("Blood Glucose (mg/dL)")
    axes[1].legend(loc="upper right", fontsize=8)
    axes[1].grid(True, alpha=0.3)

    plt.tight_layout()
    plot_path = "multisubject_evaluation.png"
    plt.savefig(plot_path)
    plt.close()
    print(f"-> Saved evaluation plot to: {plot_path}")

    # Also save summary table as CSV for review report
    loso_summary_df.to_csv("dataset/extracted_features/loso_validation_summary.csv", index=False)
    print("-> Saved LOSO cross-validation summary to: dataset/extracted_features/loso_validation_summary.csv")

if __name__ == "__main__":
    main()
