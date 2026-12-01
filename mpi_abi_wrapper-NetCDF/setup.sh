#!/bin/bash

# modules for Lucia (need to be adapted for other clusters)
module load EasyBuild/2024a

#module load OpenMPI/5.0.3-GCC-13.3.0
#prefix=$HOME/openmpi-5.0.3-mpi-abi

module load OpenMPI/5.0.3-NVHPC-25.1-CUDA-12.6.0
prefix=$HOME/openmpi-5.0.3-mpi-abi-cuda

SRC="$PWD"
mkdir -p $HOME/src && cd $HOME/src

git clone https://github.com/eschnett/mpi_abi_wrapper
(cd mpi_abi_wrapper
 git checkout v1.2.1
 cmake -Bbuild -DCMAKE_INSTALL_PREFIX=$prefix -DCMAKE_BUILD_TYPE=Release
 patch -p0  < "$SRC/mpiwrapper_impl_config.patch"
 cmake --build build
 cmake --install build)


julia --project=. <<EOF
using Pkg;
Pkg.instantiate()
using MPIPreferences
MPIPreferences.use_jll_binary("MPIABI_jll")
EOF
