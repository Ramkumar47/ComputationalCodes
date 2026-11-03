#!/bin/julia
#==============================================================================
Dense neural networks from scratch in Julia

Ramkumar
Tue Nov  3 10:04:16 AM IST 2026
==============================================================================#

include("customFunctions.jl")

using DataFrames, CSV, Plots

#=============================================================================#

# reading csv file
data = CSV.read("trialData.csv", DataFrame)

# defining the network
net = DenseNet(
    [
        initLayer(1,10),
        initLayer(10,10),
        initLayer(10,10),
        initLayer(10,10),
        initLayer(10,3, activation = x -> x,
                  activationDerivative=x->1.0) # Linear activation for output layer
    ]
)

# normalizing input data
time = (data.time.-minimum(data.time))./(maximum(data.time)-minimum(data.time))

epochs = 20000

# loading the model if it exists
if isfile("model.jls")
    net = deserialize("model.jls")
    println("Model loaded from file.")
else
    println("No pre-trained model found. Training from scratch.")
end

# training the network with SGD
for epoch in 1:epochs
    lossVal = 0.0
    for i in 1:size(data,1)
        # forward pass
        local x = [time[i]]
        # local y = [data[i,2],data[i,3],data[i,4]] # V, alpha, beta
        local y = [data[i,3]]
        local yHat = forward(net,x)

        # loss computation
        lossVal += loss(yHat,y)

        # backpropagation
        backPropagate(net, x, y)

        # updating weights
        updateWeights(net, 0.001)

        # clearing gradients
        clearGradients(net)
    end

    println("Epoch: $epoch, Loss: $(lossVal/size(data,1))")
end

# inferring the output
VHat, alphaHat, betaHat = zeros(size(data,1)), zeros(size(data,1)), zeros(size(data,1))
for i in 1:size(data,1)
    local x = [time[i]]
    local yHat = forward(net,x)
    VHat[i], alphaHat[i], betaHat[i] = yHat[1], yHat[2], yHat[3]
end

# appending and saving the data to csv
data[!,:VHat]     = VHat
data[!,:alphaHat] = alphaHat
data[!,:betaHat]  = betaHat
CSV.write("estimatedData.csv", data)

# saving the network
serialize("model.jls", net)

# plotting and saving outputs
pV = plot(data.time, data.V, label="V", xlabel="Time", ylabel="V",
          title="V vs Time", dpi=300, size=(800,600))
plot!(data.time, VHat, label="VHat", xlabel="Time", ylabel="V", title="V vs Time",
      dpi=300, size=(800,600))
savefig(pV, "V.png")

pAlpha = plot(data.time, data.alpha, label="alpha", xlabel="Time",
              ylabel="alpha", title="alpha vs Time",dpi=300, size=(800,600))
plot!(data.time, alphaHat, label="alphaHat", xlabel="Time", ylabel="alpha",
      title="alpha vs Time",dpi=300, size=(800,600))
savefig(pAlpha, "alpha.png")

pBeta = plot(data.time, data.beta, label="beta", xlabel="Time", ylabel="beta",
             title="beta vs Time",dpi=300, size=(800,600))
plot!(data.time, betaHat, label="betaHat", xlabel="Time", ylabel="beta",
      title="beta vs Time",dpi=300, size=(800,600))
savefig(pBeta, "beta.png")

println("End")

#=============================================================================#
