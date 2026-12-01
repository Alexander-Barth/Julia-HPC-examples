
## Setup

Setup the example (need to be run only once), this will install `mpi_abi_wrapper` in your $HOME.

```bash
./setup.sh
```

See also the [installation instructions of mpi_abi_wrapper](https://github.com/eschnett/mpi_abi_wrapper) for more information.

Check the configured MPI library for MPI.jl

```bash
cat LocalPreferences.toml
```

It should mention `MPIABI_jll`.

Check the wrapped library:

```bash
ldd ~/openmpi-5.0.3-mpi-abi/lib64/libmpiwrapper.so
```

## Submitting the job

Run as:

```bash
sbatch --partition=debug --account=$SLURM_ACCOUNT job.sh script.jl
sbatch --partition=debug --account=$SLURM_ACCOUNT job.sh script-serial-netcdf.jl
sbatch --partition=debug --account=$SLURM_ACCOUNT job.sh script-parallel-netcdf.jl
```

where you replace `$SLURM_ACCOUNT` by your account name or drop this parameter if this is not necessary for your cluster and use the appropriate partition name.


# Troubleshooting

## Runtime environment uses unsupported PMI

Error message

```
check_MPIR_CVAR_PMI_VERSION(168):  Runtime environment uses unsupported PMI version PMIx. Aborting.
```

Use

```
srun --mpi=pmi2 ...
```

or

```
export SLURM_MPI_TYPE=pmi2
```

see `srun --mpi=list` for supported plugin types.


```
/gpfs/home/acad/ulg-gher/abarth/src/mpi_abi_wrapper/gen/mpiwrapper/constants.c: In function ‘mpiwrapper_datatype_fromabi’:
/gpfs/home/acad/ulg-gher/abarth/src/mpi_abi_wrapper/gen/mpiwrapper/constants.c:280:27: error: ‘MPI_REAL16’ undeclared (first use in this function); did you mean ‘MPI_REAL8’?
  280 |   case 0x000002e2: return MPI_REAL16; /* MPIABI_REAL16 */
      |                           ^~~~~~~~~~
      |                           MPI_REAL8
/gpfs/home/acad/ulg-gher/abarth/src/mpi_abi_wrapper/gen/mpiwrapper/constants.c:280:27: note: each undeclared identifier is reported only once for each function it appears in
/gpfs/home/acad/ulg-gher/abarth/src/mpi_abi_wrapper/gen/mpiwrapper/constants.c:286:27: error: ‘MPI_COMPLEX32’ undeclared (first use in this function); did you mean ‘MPI_COMPLEX16’?
  286 |   case 0x000002eb: return MPI_COMPLEX32; /* MPIABI_COMPLEX32 */
      |                           ^~~~~~~~~~~~~
      |                           MPI_COMPLEX16
```

```
$ diff /gpfs/home/acad/ulg-gher/abarth/src/mpi_abi_wrapper/build/wrapper-include/mpiwrapper_impl_config.h.orig /gpfs/home/acad/ulg-gher/abarth/src/mpi_abi_wrapper/build/wrapper-include/mpiwrapper_impl_config.h
62c62
< #define MPIWRAPPER_HAVE_MPI_COMPLEX32 1
---
> //#define MPIWRAPPER_HAVE_MPI_COMPLEX32 1
309c309
< #define MPIWRAPPER_HAVE_MPI_REAL16 1
---
> //#define MPIWRAPPER_HAVE_MPI_REAL16 1
```