# MoE datadriven

here, the MoE model is built with pytorch and trained using data to see
if the model can capture the shock.
Also, the sigmoid function with trainable x_s is used as the gating network/function

$$
g1(x) = \sigma(\frac{x_s-x}{\tau})
g2(x) = 1-g1(x)
$$

$x_s$ is the shock location and $\tau$ controls the smoothness in the shock region.

The dataset is a synthetic data with sine wave split in two parts with a shock
in between. The model is trained to predict the output of the sine wave given
the input.
