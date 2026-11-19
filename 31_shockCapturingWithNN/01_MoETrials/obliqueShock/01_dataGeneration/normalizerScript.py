#!/bin/python3
"""============================================================================
normalizing script

Ramkumar
Thu Nov 19 12:29:47 PM IST 2026
============================================================================"""

# importing needed modules
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt

#==============================================================================

# reading dataset
fid = pd.read_csv("oblique_shock.csv")

# normalizing the columns
a,b = -0.95,0.95
for col in fid.columns:
    fid[col] = (fid[col] - fid[col].min()) / (fid[col].max() - fid[col].min())
    fid[col] = fid[col] * (b - a) + a

# writing back the file
fid.to_csv("oblique_shock_normalized.csv", index=False)

print("End")


#==============================================================================
