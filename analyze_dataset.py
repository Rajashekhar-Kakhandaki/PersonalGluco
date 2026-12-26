import os
import pickle
import numpy as np
import pandas as pd

DATA_PATH = "dataset/processed/c1s01_processed"

files = sorted(
    [f for f in os.listdir(DATA_PATH) if f.endswith(".pkl")],
    key=lambda x: int(x.replace(".pkl", ""))
)

glucose_values = []
timestamps = []
durations = []

for file in files:

    path = os.path.join(DATA_PATH, file)

    with open(path, "rb") as f:
        data = pickle.load(f)

    glucose_values.append(float(data["glucose"]))
    timestamps.append(data["Timestamp"])

    # Calculate PPG recording duration
    ppg_time = data["e4"]["BVP"]["Time"]

    if len(ppg_time) > 1:
        duration = (
            ppg_time[-1] - ppg_time[0]
        ) / np.timedelta64(1, "s")

        durations.append(duration)


glucose = np.array(glucose_values)

print("========== DATASET SUMMARY ==========")

print("Total samples:", len(files))

print("\nGLUCOSE STATISTICS")

print("Minimum:", np.min(glucose))
print("Maximum:", np.max(glucose))
print("Mean:", np.mean(glucose))
print("Median:", np.median(glucose))
print("Standard deviation:", np.std(glucose))

print("\nGLUCOSE MISSING VALUES:",
      np.isnan(glucose).sum())

print("\nPPG DURATION")

print("Minimum:", np.min(durations))
print("Maximum:", np.max(durations))
print("Average:", np.mean(durations))

print("\nFIRST 10 GLUCOSE VALUES")

print(glucose[:10])

print("\nFIRST 10 TIMESTAMPS")

print(timestamps[:10])
