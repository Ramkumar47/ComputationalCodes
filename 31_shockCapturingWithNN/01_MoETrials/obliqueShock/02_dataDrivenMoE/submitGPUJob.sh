#!/bin/bash -login
# Propogate environment variables to compute node
#SBATCH --export=ALL

# Set default partition to medium
#SBATCH --partition=gpu-mig
#SBATCH --gres=gpu:nvidia_h100_nvl_1g.12gb:1

# set the number of nodes
#SBATCH --nodes=1

# optional node list
#SBATCH --nodelist=gpunode3

# set the number of tasks (processes) per node.
#SBATCH --ntasks-per-node=1

# set the number of cpus per task
#SBATCH --cpus-per-task=64

# set name of job
#SBATCH --job-name=MoE

# mail alert at start, end and abortion of execution
#SBATCH --mail-type=ALL

# send mail to this address
#SBATCH --mail-user=ramkumars.24@res.iist.ac.in

module purge
module use /opt/apps/modulefiles
module load cuda/13.3
module load pytorch
module load science/2026.08

python script_MoE.py > log.run 2>&1

curl -d "MoE system done at $(date)" ntfy.sh/AgniCluster

sacct -j "$SLURM_JOB_ID" --format=JobID,JobName,Partition,Submit,Start,End,Elapsed,State,ExitCode,Reason,NodeList,AllocTRES > jobStats_$SLURM_JOB_ID.txt
