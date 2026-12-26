import pickle
import os
import numpy as np
import pandas as pd

# Dataset directory
DATA_PATH = "dataset/processed/c1s01_processed"

# Get all pickle files
files = sorted(
    [f for f in os.listdir(DATA_PATH) if f.endswith(".pkl")],
    key=lambda x: int(x.replace(".pkl", ""))
)

print("Total processed segments:", len(files))

# Load first segment
file_path = os.path.join(DATA_PATH, files[0])

with open(file_path, "rb") as f:
    data = pickle.load(f)

print("\nFile:", files[0])
print("Main data type:", type(data))


def inspect(obj, name="data", level=0):
    indent = " " * level

    print(f"\n{indent}{name}: {type(obj)}")

    if isinstance(obj, dict):
        for key, value in obj.items():
            inspect(value, str(key), level + 4)

    elif isinstance(obj, pd.DataFrame):
        print(indent, "Shape:", obj.shape)
        print(indent, "Columns:", list(obj.columns))
        print(indent, obj.head(3))

    elif isinstance(obj, pd.Series):
        print(indent, "Shape:", obj.shape)
        print(indent, obj.head(3))

    elif isinstance(obj, np.ndarray):
        print(indent, "Shape:", obj.shape)
        print(indent, "Data type:", obj.dtype)
        print(indent, "First values:", obj.flatten()[:5])

    elif isinstance(obj, (list, tuple)):
        print(indent, "Length:", len(obj))
        if len(obj) > 0:
            inspect(obj[0], "first_element", level + 4)

    else:
        print(indent, "Value:", repr(obj)[:200])


inspect(data)