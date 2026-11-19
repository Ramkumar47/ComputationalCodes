#!/bin/python3
"""============================================================================
Mixture of Experts (MoE) model for shock capturing

Ramkumar
Wed Nov 18 02:26:28 PM IST 2026
============================================================================"""

# importing needed modules
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import torch
import torch.nn as nn
import torch.nn.functional as F

# setting precision
torch.set_default_dtype(torch.float32)
torch.set_float32_matmul_precision("high")
# setting random seed for reproducibility
torch.random.manual_seed(1)
# choosing device
device = torch.device("cuda" if torch.cuda.is_available() else "cpu")

#==============================================================================

# building Experts network class
class ExpertNN(nn.Module):
    def __init__(self, inputDim=1, hiddenDim=5, outputDim=1):
        super(ExpertNN, self).__init__()
        self.fc1 = nn.Linear(inputDim, hiddenDim)
        self.fc2 = nn.Linear(hiddenDim, hiddenDim)
        self.fc3 = nn.Linear(hiddenDim, hiddenDim)
        self.fc4 = nn.Linear(hiddenDim, outputDim)

    def forward(self, x):
        x = F.tanh(self.fc1(x))
        x = F.tanh(self.fc2(x))
        x = F.tanh(self.fc3(x))
        x = self.fc4(x)
        return x

# defining MoE model class
class MoE(nn.Module):
    def __init__(self, inputDim=1, hiddenDim=5, outputDim=1, numExperts=2):
        super(MoE, self).__init__()
        self.numExperts = numExperts
        self.experts = nn.ModuleList([ExpertNN(inputDim, hiddenDim, outputDim) for _ in range(numExperts)])
        # self.gatingNetwork = nn.Linear(inputDim, numExperts)
        self.x_s = nn.Parameter(torch.tensor(1.0))

    def forward(self, x):
        # # compute gating weights
        # gatingWeights = F.softmax(self.gatingNetwork(x), dim=1)

        # compute expert outputs
        expertOutputs = torch.stack([expert(x) for expert in self.experts], dim=1)

        # # compute final output as weighted sum of expert outputs
        # output = torch.sum(gatingWeights.unsqueeze(2) * expertOutputs, dim=1)

        # computing final output using gating function
        g1, g2 = self.gatingFunction(x,tau = 0.1)
        output = g1 * expertOutputs[:,0,:] + g2 * expertOutputs[:,1,:]

        return output

    def gatingFunction(self,x,tau=1.0):
        # compute gating weights
        g1 = F.sigmoid((self.x_s - x)/tau)
        g2 = 1-g1
        return g1, g2

# creating dataset
x = np.linspace(-np.pi,np.pi,1001).reshape(-1,1)
T = np.sin(x)*0.5 - np.where(x<0,1,0)*0.5
fid = pd.DataFrame(np.hstack((x,T)),columns=["x","T"])

# reading dataset
x = torch.tensor(x, dtype=torch.float32).unsqueeze(1).to(device)
T = torch.tensor(T, dtype=torch.float32).unsqueeze(1).to(device)

# defining hyper parameters
learningRate = 0.001
numEpochs    = 10000

# defining optimizer and loss function
# model        = MoE(inputDim=1,hiddenDim=5,
#                    outputDim=1,numExperts=2).to(device)
model        = ExpertNN(inputDim=1,hiddenDim=5,outputDim=1).to(device)
optimizer    = torch.optim.Adam(model.parameters(),lr=learningRate)
lossFunction = nn.MSELoss()

# loading the model if it exists
try:
    model.load_state_dict(torch.load('MoE_model.pth'))
    print("Model loaded successfully.")
except FileNotFoundError:
    print("Model file not found. Training a new model.")

# training loop
for epoch in range(numEpochs):
    # forward pass
    outputs = model(x)
    loss = lossFunction(outputs, T)

    # backward pass and optimization
    optimizer.zero_grad()
    loss.backward()
    optimizer.step()

    # printing loss every 100 epochs
    if (epoch+1) % 100 == 0:
        print(f'Epoch [{epoch+1}/{numEpochs}], Loss: {loss.item():.4f}')

# saving the model
torch.save(model.state_dict(), 'MoE_model.pth')

# inferring the model
THat = model(x)
fid["THat"] = THat.detach().cpu().numpy().flatten()
fid.to_csv("estimatedData.csv",index=False)


# plotting the results
plt.rcParams.update({"font.size":15})
plt.figure(figsize=(16,9))
plt.plot(fid["x"],fid["T"],'or',label="given")
plt.plot(fid["x"],fid["THat"],'-b',label="estimated")
plt.grid()
plt.xlabel("x")
plt.ylabel("T")
plt.title("MoE estimation of T")
plt.legend(loc=(1.01,0.75))
plt.savefig("T.png",dpi=150,bbox_inches="tight")
plt.show()

# print("x_s = ",model.x_s.item())

#==============================================================================
