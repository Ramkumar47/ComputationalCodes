#!/bin/julia
#==============================================================================
custom function defintions

Ramkumar
Tue Nov  3 11:05:15 AM IST 2026
==============================================================================#

using Random
using Serialization

Random.seed!(1)

#=============================================================================#

# Layer struct defintion
mutable struct Layer
    W::Matrix{Float64}     # weights and bias
    b::Array{Float64,1}
    sigma::Function        # activation function and its derivative
    sigmaDerivative::Function
    dLdW::Matrix{Float64}  # loss gradients
    dLdb::Array{Float64,1}
    zOut::Array{Float64,1} # pre-activation output
    aOut::Array{Float64,1} # activation output
end

# initializing layer function
function initLayer(input_size::Int, output_size::Int;
                   activation::Function=tanh,
                   activationDerivative::Function=x -> 1 - x^2)
    l = Layer(2*rand(output_size,input_size).-1., zeros(output_size),
              activation, activationDerivative,
              zeros(output_size, input_size), zeros(output_size),
              zeros(output_size),zeros(output_size))
    return l
end

# network struct
struct DenseNet
    layers::Vector{Layer}
end

# defining forward pass function
function forward(net::DenseNet, x::Array{Float64,1})
    for layer in net.layers
        layer.zOut .= layer.W * x .+ layer.b
        x = layer.sigma.(layer.zOut)
        layer.aOut = x
    end
    return x
end

# defining MSE loss function and its derivative
function loss(y_pred::Array{Float64,1}, y_true::Array{Float64,1})
    return sum((y_pred .- y_true).^2)
end
function lossDerivative(y_pred::Array{Float64,1}, y_true::Array{Float64,1})
    return 2 * (y_pred .- y_true)
end

# defining backpropagation function
function backPropagate(net::DenseNet, x::Array{Float64,1},
                       y_true::Array{Float64,1})

    deltaL = (lossDerivative(net.layers[end].aOut, y_true)
        .*net.layers[end].sigmaDerivative.(net.layers[end].aOut))

    # looping through inner layers in reverse
    for i in length(net.layers):-1:2
        layer      =  net.layers[i]
        layer.dLdW += deltaL * net.layers[i-1].aOut'
        layer.dLdb += deltaL
        deltaL     =  ((layer.W'*deltaL)
            .*net.layers[i-1].sigmaDerivative.(net.layers[i-1].aOut))
    end
    net.layers[1].dLdW .= deltaL * x'
    net.layers[1].dLdb .= deltaL
end

# defining update weights function
function updateWeights(net::DenseNet, learning_rate::Float64)
    for layer in net.layers
        layer.W .-= learning_rate * layer.dLdW
        layer.b .-= learning_rate * layer.dLdb
    end
end

# clearing gradients
function clearGradients(net::DenseNet)
    for layer in net.layers
        layer.dLdW .= 0.0
        layer.dLdb .= 0.0
    end
end

# saving the model
function saveModel(net::DenseNet, filename::String)
    open(filename, "w") do io
        serialize(io, net)
    end
end

# loading the model
function loadModel(filename::String)::DenseNet
    open(filename, "r") do io
        return deserialize(io)
    end
end


#=============================================================================#
