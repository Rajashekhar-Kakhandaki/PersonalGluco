"""
PersonalGluco-AI: Feature Extraction Pipeline
Extracts wearable-compatible physiological features (PPG, Skin Temp, Motion SQI)
from PhysioCGM processed segments and outputs a clean dataset for AI model training.
"""

import os
import glob
import pickle
import argparse
import numpy as np
import pandas as pd
from scipy import signal
from scipy.stats import skew, kurtosis
from tqdm import tqdm

def extract_segment_features(data, participant_id, segment_id, min_duration=240.0):
    """
    Extracts structured, wearable-ready features from a single 5-minute segment dictionary.
    Returns None if segment is too short or corrupted.
    """
    # 1. Basic segment validation
    if "e4" not in data or "BVP" not in data["e4"] or "TEMP" not in data["e4"] or "ACC" not in data["e4"]:
        return None
    
    bvp_dict = data["e4"]["BVP"]
    temp_dict = data["e4"]["TEMP"]
    acc_dict = data["e4"]["ACC"]
    
    if len(bvp_dict.get("Time", [])) < 2:
        return None
    
    # Calculate duration in seconds
    t = bvp_dict["Time"]
    duration = (t[-1] - t[0]) / np.timedelta64(1, "s")
    if duration < min_duration:
        return None
    
    bvp = np.asarray(bvp_dict.get("BVP", []), dtype=np.float64)
    # Check minimum samples (64 Hz * 200s ~ 12,800 samples)
    if len(bvp) < 12000:
        return None

    features = {
        "participant_id": participant_id,
        "segment_id": int(segment_id),
        "timestamp": str(data.get("Timestamp", "")),
        "duration_sec": round(float(duration), 2),
        "glucose": float(data.get("glucose", np.nan))
    }
    
    # Check target validity
    if np.isnan(features["glucose"]) or features["glucose"] <= 0:
        return None

    # -------------------------------------------------------------
    # 2. PPG / BVP Feature Extraction (Fs = 64 Hz)
    # -------------------------------------------------------------
    fs_ppg = 64.0
    
    # Butterworth 4th-order Bandpass filter [0.5 Hz - 8.0 Hz] to isolate arterial pulse
    sos = signal.butter(4, [0.5, 8.0], btype="bandpass", fs=fs_ppg, output="sos")
    bvp_clean = signal.sosfiltfilt(sos, bvp)
    
    # Statistical morphology
    features["ppg_mean"] = float(np.mean(bvp_clean))
    features["ppg_std"] = float(np.std(bvp_clean))
    features["ppg_skew"] = float(skew(bvp_clean))
    features["ppg_kurtosis"] = float(kurtosis(bvp_clean))
    features["ppg_energy"] = float(np.mean(bvp_clean ** 2))
    
    # Systolic Peak Detection (Pulse Rate & Pulse Rate Variability)
    # Human heart rate typically 40-180 bpm -> 0.33s - 1.5s interval -> min distance ~ 0.4s
    min_peak_dist = int(0.4 * fs_ppg) # ~25 samples
    prominence = max(0.1, float(np.std(bvp_clean) * 0.3))
    peaks, _ = signal.find_peaks(bvp_clean, distance=min_peak_dist, prominence=prominence)
    
    if len(peaks) >= 5:
        ibi = np.diff(peaks) / fs_ppg * 1000.0 # Inter-Beat Intervals in ms
        # Filter physiologically impossible beat intervals (<300ms or >1500ms)
        valid_ibi = ibi[(ibi >= 300) & (ibi <= 1500)]
        
        if len(valid_ibi) >= 5:
            features["ppg_hr"] = float(60.0 / (np.mean(valid_ibi) / 1000.0))
            features["ppg_ibi_mean"] = float(np.mean(valid_ibi))
            features["ppg_sdnn"] = float(np.std(valid_ibi))
            features["ppg_rmssd"] = float(np.sqrt(np.mean(np.diff(valid_ibi) ** 2))) if len(valid_ibi) > 1 else 0.0
            
            # Pulse amplitude (height of systolic peaks)
            peak_amps = bvp_clean[peaks]
            features["ppg_pulse_amp_mean"] = float(np.mean(peak_amps))
            features["ppg_pulse_amp_std"] = float(np.std(peak_amps))
        else:
            features["ppg_hr"] = np.nan
            features["ppg_ibi_mean"] = np.nan
            features["ppg_sdnn"] = np.nan
            features["ppg_rmssd"] = np.nan
            features["ppg_pulse_amp_mean"] = np.nan
            features["ppg_pulse_amp_std"] = np.nan
    else:
        features["ppg_hr"] = np.nan
        features["ppg_ibi_mean"] = np.nan
        features["ppg_sdnn"] = np.nan
        features["ppg_rmssd"] = np.nan
        features["ppg_pulse_amp_mean"] = np.nan
        features["ppg_pulse_amp_std"] = np.nan

    # -------------------------------------------------------------
    # 3. Skin Temperature Features (Fs = 4 Hz)
    # -------------------------------------------------------------
    temp = np.asarray(temp_dict.get("TEMP", []), dtype=np.float64)
    if len(temp) > 10:
        features["temp_mean"] = float(np.mean(temp))
        features["temp_std"] = float(np.std(temp))
        features["temp_min"] = float(np.min(temp))
        features["temp_max"] = float(np.max(temp))
        features["temp_range"] = float(np.max(temp) - np.min(temp))
        
        # Thermal trend / slope across the 5 minutes (deg C per minute)
        time_axis_min = np.linspace(0, duration / 60.0, len(temp))
        slope, _ = np.polyfit(time_axis_min, temp, 1)
        features["temp_slope"] = float(slope)
    else:
        features["temp_mean"] = np.nan
        features["temp_std"] = np.nan
        features["temp_min"] = np.nan
        features["temp_max"] = np.nan
        features["temp_range"] = np.nan
        features["temp_slope"] = np.nan

    # -------------------------------------------------------------
    # 4. Accelerometer & Signal Quality Index (SQI) (Fs = 32 Hz)
    # -------------------------------------------------------------
    acc_x = np.asarray(acc_dict.get("x", []), dtype=np.float64)
    acc_y = np.asarray(acc_dict.get("y", []), dtype=np.float64)
    acc_z = np.asarray(acc_dict.get("z", []), dtype=np.float64)
    
    if len(acc_x) > 10:
        # Acceleration magnitude in raw units (64 units ~ 1g)
        acc_mag = np.sqrt(acc_x**2 + acc_y**2 + acc_z**2)
        features["acc_mean"] = float(np.mean(acc_mag))
        features["acc_std"] = float(np.std(acc_mag))
        features["acc_max"] = float(np.max(acc_mag))
        
        # Motion-based Signal Quality Index (1.0 = completely still, 0.0 = intense motion)
        # Empirical scale: std < 2 is quiet resting, std > 15 is active movement
        features["sqi_motion"] = float(np.clip(np.exp(-features["acc_std"] / 5.0), 0.0, 1.0))
    else:
        features["acc_mean"] = np.nan
        features["acc_std"] = np.nan
        features["acc_max"] = np.nan
        features["sqi_motion"] = np.nan

    # -------------------------------------------------------------
    # 5. Optional Zephyr Summary Info (if present in dataset)
    # -------------------------------------------------------------
    if "zephyr" in data and "Summary" in data["zephyr"]:
        summ = data["zephyr"]["Summary"]
        hr_arr = np.asarray(summ.get("HR", []), dtype=np.float64)
        br_arr = np.asarray(summ.get("BR", []), dtype=np.float64)
        act_arr = np.asarray(summ.get("Activity", []), dtype=np.float64)
        
        features["zephyr_hr_mean"] = float(np.mean(hr_arr)) if len(hr_arr) > 0 else np.nan
        features["zephyr_br_mean"] = float(np.mean(br_arr)) if len(br_arr) > 0 else np.nan
        features["zephyr_activity_mean"] = float(np.mean(act_arr)) if len(act_arr) > 0 else np.nan
    else:
        features["zephyr_hr_mean"] = np.nan
        features["zephyr_br_mean"] = np.nan
        features["zephyr_activity_mean"] = np.nan

    return features

def process_participant(participant_dir, output_csv_path, min_duration=240.0):
    """
    Processes all .pkl segments for a given participant directory and saves to CSV.
    """
    participant_name = os.path.basename(os.path.normpath(participant_dir))
    # Normalize name (e.g. c1s01_processed -> c1s01)
    subject_id = participant_name.replace("_processed", "")
    
    pkl_files = sorted(
        [f for f in os.listdir(participant_dir) if f.endswith(".pkl")],
        key=lambda x: int(os.path.splitext(x)[0]) if os.path.splitext(x)[0].isdigit() else 999999
    )
    
    print(f"\nProcessing Participant: {subject_id} ({len(pkl_files)} segments found)...")
    
    rows = []
    skipped_short = 0
    skipped_corrupt = 0
    
    for file in tqdm(pkl_files, desc=f"Extracting {subject_id}"):
        seg_id = os.path.splitext(file)[0]
        file_path = os.path.join(participant_dir, file)
        
        try:
            with open(file_path, "rb") as f:
                data = pickle.load(f)
            
            feat = extract_segment_features(data, subject_id, seg_id, min_duration=min_duration)
            if feat is not None:
                rows.append(feat)
            else:
                skipped_short += 1
        except Exception:
            skipped_corrupt += 1

    df = pd.DataFrame(rows)
    # Drop rows where critical physiological signals couldn't compute valid HR/PPG/Temp
    initial_count = len(df)
    df = df.dropna(subset=["ppg_hr", "temp_mean", "acc_mean", "glucose"])
    
    print(f"Extraction Complete for {subject_id}:")
    print(f"  - Total segments: {len(pkl_files)}")
    print(f"  - Usable valid segments: {len(df)}")
    print(f"  - Skipped (<{min_duration}s or missing signal): {skipped_short}")
    if skipped_corrupt > 0:
        print(f"  - Corrupt files: {skipped_corrupt}")
        
    os.makedirs(os.path.dirname(output_csv_path), exist_ok=True)
    df.to_csv(output_csv_path, index=False)
    print(f"  -> Saved clean features to: {output_csv_path}")
    return df

def main():
    parser = argparse.ArgumentParser(description="Extract Wearable Features for PersonalGluco-AI")
    parser.add_argument("--data_dir", default="dataset/processed", help="Path to processed dataset directory")
    parser.add_argument("--output_dir", default="dataset/extracted_features", help="Output directory for CSV files")
    parser.add_argument("--min_duration", default=240.0, type=float, help="Minimum segment duration (seconds)")
    args = parser.parse_args()

    if not os.path.exists(args.data_dir):
        print(f"Error: Directory '{args.data_dir}' not found.")
        return

    # Discover all participant folders
    subdirs = [
        os.path.join(args.data_dir, d) 
        for d in os.listdir(args.data_dir) 
        if os.path.isdir(os.path.join(args.data_dir, d))
    ]
    
    if not subdirs:
        print(f"No participant folders found inside '{args.data_dir}'.")
        return

    print("==========================================================")
    print(" PersonalGluco-AI: Multimodal Wearable Feature Extractor  ")
    print("==========================================================")
    print(f"Found {len(subdirs)} participant directory/directories: {[os.path.basename(s) for s in subdirs]}")
    
    all_dfs = []
    for participant_dir in subdirs:
        part_name = os.path.basename(os.path.normpath(participant_dir)).replace("_processed", "")
        out_csv = os.path.join(args.output_dir, f"features_{part_name}.csv")
        df_part = process_participant(participant_dir, out_csv, min_duration=args.min_duration)
        all_dfs.append(df_part)

    if len(all_dfs) > 1:
        combined_df = pd.concat(all_dfs, ignore_index=True)
        combined_csv = os.path.join(args.output_dir, "features_all_participants.csv")
        combined_df.to_csv(combined_csv, index=False)
        print(f"\n[SUCCESS] Combined {len(combined_df)} total samples saved to: {combined_csv}")

if __name__ == "__main__":
    main()
