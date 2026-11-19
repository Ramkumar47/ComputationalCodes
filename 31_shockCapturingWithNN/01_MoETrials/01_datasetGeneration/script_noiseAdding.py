#!/bin/python3
"""============================================================================
noise addition and data pre-processing script

Ramkumar
Wed Nov 18 01:48:51 PM IST 2026
============================================================================"""

# importing needed modules
import os
import numpy as np
import pandas as pd
import matplotlib

if not os.environ.get("DISPLAY"):
    matplotlib.use("Agg")

import matplotlib.pyplot as plt

#==============================================================================

# reading dataset

cols = ["idx","x","A","rho","V","T","p","M","mDot"]
fid = pd.read_csv("00_dataFromBook/shock_capturing_steady_state.csv",
                  names=cols, header=None, skiprows=1)
fid = fid.drop(columns=["idx"])

# fid = pd.read_csv("01_dataFromCFD/machdata.csv")

# adding noise to the data
np.random.seed(47)  # for reproducibility
noise     = np.random.normal(0, 0.01, fid.shape)
fid_noisy = fid + noise

# adding noisy data to the original dataset
for col in fid.columns:
    fid[col + "n"] = fid_noisy[col]

# normalizing function definition
def normalizeData(x):
    a = -0.95
    b = 0.95
    x_min = np.min(x)
    x_max = np.max(x)
    x_norm = a + (x - x_min) * (b - a) / (x_max - x_min)
    return x_norm

df = fid.copy()
for col in df.columns:
    df[col] = normalizeData(df[col])

# writing both normalized and noisy data to a csv file
df.to_csv("normalizedData.csv", index=False)
fid.to_csv("originalScaleData.csv", index=False)

print("End")

#==============================================================================
