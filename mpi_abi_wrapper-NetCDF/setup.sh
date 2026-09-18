#!/bin/bash

# modules for Lucia (need to be adapted for other clusters)
module load EasyBuild/2024a OpenMPI/5.0.3-GCC-13.3.0

mkdir -p $HOME/src && cd $HOME/src
git clone https://github.com/eschnett/mpi_abi_wrapper
(cd mpi_abi_wrapper
cmake -Bbuild -DCMAKE_INSTALL_PREFIX=$HOME/openmpi-5.0.3-mpi-abi -DCMAKE_BUILD_TYPE=Release
cmake --build build
cmake --install build)


julia --project=. <<EOF
using Pkg;
Pkg.instantiate()
using MPIPreferences
MPIPreferences.use_jll_binary("MPIABI_jll")
EOF
