#!/usr/bin/env julia
# 2D compressible Euler, standing oblique shock in a duct with wall reflection
# (Yee et al. 1989 test: M1 = 2.9, shock angle 29 deg).
# Scheme: finite volume, MUSCL (minmod, primitive variables), HLLC, SSP-RK3,
#         uniform Cartesian grid. No external packages needed.
#
# Usage:  julia euler2d_oblique.jl [nx ny] [--plot]
# Output: oblique_shock.csv  (columns: x,y,rho,u,v,p at cell centres)

using Printf

const γ  = 1.4
const NG = 2                      # ghost layers

# ---------- thermodynamics ----------
prim2cons(ρ, u, v, p) = (ρ, ρ*u, ρ*v, p/(γ-1) + 0.5*ρ*(u^2 + v^2))
cons2prim(r, mx, my, E) = (r, mx/r, my/r, (γ-1)*(E - 0.5*(mx^2 + my^2)/r))

minmod(a, b) = a*b <= 0.0 ? 0.0 : (abs(a) < abs(b) ? a : b)

# ---------- HLLC flux in the x-direction (n = x, t = y) ----------
function hllc(ρL, uL, vL, pL, ρR, uR, vR, pR)
    aL = sqrt(γ*pL/ρL);  aR = sqrt(γ*pR/ρR)
    EL = pL/(γ-1) + 0.5*ρL*(uL^2 + vL^2)
    ER = pR/(γ-1) + 0.5*ρR*(uR^2 + vR^2)
    SL = min(uL - aL, uR - aR)
    SR = max(uL + aL, uR + aR)
    FL = (ρL*uL, ρL*uL^2 + pL, ρL*uL*vL, uL*(EL + pL))
    FR = (ρR*uR, ρR*uR^2 + pR, ρR*uR*vR, uR*(ER + pR))
    SL >= 0 && return FL
    SR <= 0 && return FR
    SM = (pR - pL + ρL*uL*(SL - uL) - ρR*uR*(SR - uR)) /
         (ρL*(SL - uL) - ρR*(SR - uR))
    if SM >= 0
        f   = ρL*(SL - uL)/(SL - SM)
        Us  = (f, f*SM, f*vL, f*(EL/ρL + (SM - uL)*(SM + pL/(ρL*(SL - uL)))))
        UL  = (ρL, ρL*uL, ρL*vL, EL)
        return FL .+ SL .* (Us .- UL)
    else
        f   = ρR*(SR - uR)/(SR - SM)
        Us  = (f, f*SM, f*vR, f*(ER/ρR + (SM - uR)*(SM + pR/(ρR*(SR - uR)))))
        UR  = (ρR, ρR*uR, ρR*vR, ER)
        return FR .+ SR .* (Us .- UR)
    end
end

# ---------- exact oblique-shock states (Rankine-Hugoniot) ----------
# Pre-shock: flow along +x. Shock leaves the top-left corner going down-right at angle β.
function oblique_states(M1, βdeg)
    β  = deg2rad(βdeg)
    ρ1 = 1.0;  a1 = 1.0;  p1 = ρ1*a1^2/γ;  U = M1*a1
    M1n = M1*sin(β)
    r   = (γ+1)*M1n^2 / ((γ-1)*M1n^2 + 2)           # ρ2/ρ1
    p2  = p1*(1 + 2γ/(γ+1)*(M1n^2 - 1))
    un2 = U*sin(β)/r                                  # normal velocity after shock
    u2  = un2*sin(β) + U*cos(β)^2
    v2  = un2*cos(β) - U*sin(β)*cos(β)
    return (ρ1, U, 0.0, p1), (r*ρ1, u2, v2, p2)
end

# ---------- boundary conditions ----------
function apply_bc!(U, c1, c2)
    N, M = size(U, 2), size(U, 3)
    for j in 1:M, i in 1:NG, k in 1:4               # left: supersonic inflow
        U[k, i, j] = c1[k]
    end
    for j in 1:M, g in 1:NG, k in 1:4               # right: zero-gradient outflow
        U[k, N-NG+g, j] = U[k, N-NG, j]
    end
    for i in 1:N, g in 1:NG                         # bottom: slip wall (mirror, v -> -v)
        for k in 1:4
            U[k, i, NG+1-g] = U[k, i, NG+g]
        end
        U[3, i, NG+1-g] = -U[3, i, NG+g]
    end
    for i in 1:N, j in M-NG+1:M, k in 1:4           # top: post-shock state
        U[k, i, j] = c2[k]
    end
end

# ---------- spatial residual: dU/dt = -div(F) ----------
function residual!(R, U, W, Sx, Sy, Fx, Fy, dx, dy)
    N, M = size(U, 2), size(U, 3)
    for j in 1:M, i in 1:N
        ρ, u, v, p = cons2prim(U[1,i,j], U[2,i,j], U[3,i,j], U[4,i,j])
        W[1,i,j] = ρ;  W[2,i,j] = u;  W[3,i,j] = v;  W[4,i,j] = p
    end
    for j in 2:M-1, i in 2:N-1, k in 1:4
        Sx[k,i,j] = minmod(W[k,i,j] - W[k,i-1,j], W[k,i+1,j] - W[k,i,j])
        Sy[k,i,j] = minmod(W[k,i,j] - W[k,i,j-1], W[k,i,j+1] - W[k,i,j])
    end
    # x-interfaces (between cell i and i+1)
    for j in 3:M-2, i in 2:N-2
        f = hllc(W[1,i,j]   + 0.5*Sx[1,i,j],   W[2,i,j]   + 0.5*Sx[2,i,j],
                 W[3,i,j]   + 0.5*Sx[3,i,j],   W[4,i,j]   + 0.5*Sx[4,i,j],
                 W[1,i+1,j] - 0.5*Sx[1,i+1,j], W[2,i+1,j] - 0.5*Sx[2,i+1,j],
                 W[3,i+1,j] - 0.5*Sx[3,i+1,j], W[4,i+1,j] - 0.5*Sx[4,i+1,j])
        for k in 1:4; Fx[k,i,j] = f[k]; end
    end
    # y-interfaces (between cell j and j+1): swap (u,v) so the solver sees a normal-x problem
    for j in 2:M-2, i in 3:N-2
        f = hllc(W[1,i,j]   + 0.5*Sy[1,i,j],   W[3,i,j]   + 0.5*Sy[3,i,j],
                 W[2,i,j]   + 0.5*Sy[2,i,j],   W[4,i,j]   + 0.5*Sy[4,i,j],
                 W[1,i,j+1] - 0.5*Sy[1,i,j+1], W[3,i,j+1] - 0.5*Sy[3,i,j+1],
                 W[2,i,j+1] - 0.5*Sy[2,i,j+1], W[4,i,j+1] - 0.5*Sy[4,i,j+1])
        Fy[1,i,j] = f[1];  Fy[2,i,j] = f[3];  Fy[3,i,j] = f[2];  Fy[4,i,j] = f[4]
    end
    for j in 3:M-2, i in 3:N-2, k in 1:4
        R[k,i,j] = -(Fx[k,i,j] - Fx[k,i-1,j])/dx - (Fy[k,i,j] - Fy[k,i,j-1])/dy
    end
    return nothing
end

function stable_dt(U, dx, dy, cfl)
    N, M = size(U, 2), size(U, 3)
    s = 0.0
    for j in NG+1:M-NG, i in NG+1:N-NG
        ρ, u, v, p = cons2prim(U[1,i,j], U[2,i,j], U[3,i,j], U[4,i,j])
        a = sqrt(γ*p/ρ)
        s = max(s, (abs(u) + a)/dx + (abs(v) + a)/dy)
    end
    return cfl/s
end

# ---------- main driver ----------
function run_solver(; nx=240, ny=60, Lx=4.0, Ly=1.0, M1=2.9, βdeg=29.0,
                      cfl=0.4, tmax=12.0, tol=1e-6, maxit=200_000)
    dx, dy = Lx/nx, Ly/ny
    N, M   = nx + 2NG, ny + 2NG
    W1, W2 = oblique_states(M1, βdeg)
    c1, c2 = prim2cons(W1...), prim2cons(W2...)
    @printf("Pre-shock  (ρ,u,v,p) = %.5f %.5f %.5f %.5f\n", W1...)
    @printf("Post-shock (ρ,u,v,p) = %.5f %.5f %.5f %.5f\n", W2...)

    U  = zeros(4, N, M);  for j in 1:M, i in 1:N, k in 1:4; U[k,i,j] = c1[k]; end
    U1, U2, Un = similar(U), similar(U), similar(U)
    R  = zeros(4, N, M);  W = similar(U)
    Sx, Sy, Fx, Fy = zeros(4,N,M), zeros(4,N,M), zeros(4,N,M), zeros(4,N,M)
    ints = (NG+1:N-NG, NG+1:M-NG)

    t = 0.0; it = 0; res = Inf
    while t < tmax && it < maxit && res > tol
        dt = min(stable_dt(U, dx, dy, cfl), tmax - t)
        apply_bc!(U, c1, c2);  residual!(R, U, W, Sx, Sy, Fx, Fy, dx, dy)
        @. U1 = U + dt*R
        apply_bc!(U1, c1, c2); residual!(R, U1, W, Sx, Sy, Fx, Fy, dx, dy)
        @. U2 = 0.75*U + 0.25*(U1 + dt*R)
        apply_bc!(U2, c1, c2); residual!(R, U2, W, Sx, Sy, Fx, Fy, dx, dy)
        @. Un = U/3 + (2/3)*(U2 + dt*R)
        res = sum(abs, @view(Un[1, ints...]) .- @view(U[1, ints...])) / (dt*nx*ny)
        U, Un = Un, U
        t += dt; it += 1
        it % 500 == 0 && @printf("it=%6d  t=%7.3f  dt=%.2e  L1 ρ-residual=%.3e\n", it, t, dt, res)
    end
    @printf("Finished: it=%d  t=%.3f  residual=%.3e\n", it, t, res)
    apply_bc!(U, c1, c2)

    # primitive fields on interior cells
    xc = [(i - 0.5)*dx for i in 1:nx];  yc = [(j - 0.5)*dy for j in 1:ny]
    P = zeros(4, nx, ny)
    for j in 1:ny, i in 1:nx
        ii, jj = i + NG, j + NG
        P[:,i,j] .= cons2prim(U[1,ii,jj], U[2,ii,jj], U[3,ii,jj], U[4,ii,jj])
    end

    # ----- verification against the exact incident-shock solution (x < 1.6, before reflection) -----
    tβ = tan(deg2rad(βdeg))
    ρ1, ρ2 = W1[1], W2[1]
    l1 = 0.0; cnt = 0; plateau_err = 0.0
    for j in 1:ny, i in 1:nx
        (xc[i] < 0.1 || xc[i] > 1.6) && continue
        sd = (yc[j] - (Ly - xc[i]*tβ)) * cos(deg2rad(βdeg))     # signed distance to shock line
        ρex = sd > 0 ? ρ2 : ρ1
        l1 += abs(P[1,i,j] - ρex); cnt += 1
        abs(sd) > 4*dx && (plateau_err = max(plateau_err, abs(P[1,i,j] - ρex)))
    end
    @printf("Mean |ρ - ρ_exact| (0.1<x<1.6)           : %.4e\n", l1/cnt)
    @printf("Max plateau error (>4 cells from shock)  : %.4e\n", plateau_err)

    # shock thickness: horizontal cut at y = 0.25, 10-90 % of the density jump
    jc = argmin(abs.(yc .- 0.25));  lo = ρ1 + 0.1*(ρ2-ρ1);  hi = ρ1 + 0.9*(ρ2-ρ1)
    interp(a, b, fa, fb, lv) = a + (lv - fa)*(b - a)/(fb - fa)
    xlo = xhi = NaN
    for i in 1:nx-1
        r0, r1 = P[1,i,jc], P[1,i+1,jc]
        isnan(xlo) && r0 < lo <= r1 && (xlo = interp(xc[i], xc[i+1], r0, r1, lo))
        isnan(xhi) && r0 < hi <= r1 && (xhi = interp(xc[i], xc[i+1], r0, r1, hi))
    end
    @printf("Shock 10-90%% width along x at y=0.25     : %.2f cells\n", (xhi - xlo)/dx)

    # CSV (usable as reference / training data for PINN or MoE)
    open("oblique_shock.csv", "w") do io
        println(io, "x,y,rho,u,v,p")
        for j in 1:ny, i in 1:nx
            @printf(io, "%.6f,%.6f,%.8f,%.8f,%.8f,%.8f\n", xc[i], yc[j], P[:,i,j]...)
        end
    end
    println("Wrote oblique_shock.csv")
    return xc, yc, P
end

if abspath(PROGRAM_FILE) == @__FILE__
    nums = [parse(Int, a) for a in ARGS if all(isdigit, a)]
    nx, ny = length(nums) >= 2 ? (nums[1], nums[2]) : (240, 60)
    xc, yc, P = run_solver(nx=nx, ny=ny)
    if "--plot" in ARGS
        using Plots
        heatmap(xc, yc, P[1,:,:]', aspect_ratio=:equal, c=:viridis, title="Density", xlabel="x", ylabel="y")
        savefig("oblique_shock_density.png")
    end
end
