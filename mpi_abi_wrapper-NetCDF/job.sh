#!/bin/bash
#SBATCH --job-name=test
#SBATCH --time=00:15:00
#SBATCH --ntasks=4
#SBATCH --mem-per-cpu=700M
#SBATCH --output=slurm-%x-%j.out

# modules for Lucia (need to be adapted for other clusters)
module load EasyBuild/2024a OpenMPI/5.0.3-GCC-13.3.0

#export PATH="$HOME/openmpi-5.0.3-mpi-abi/bin:$PATH"
export LD_LIBRARY_PATH="$HOME/openmpi-5.0.3-mpi-abi/lib64:$LD_LIBRARY_PATH"

export SLURM_MPI_TYPE=pmi2

srun julia --project=. "$@"
