# # Write code for the GPU (GPU kernels)
#
# To explore the GPU computation with KernelAbstractions and CUDA we implement the
# 2D laplacian.

using Test
using CUDA
using BenchmarkTools
using KernelAbstractions

# First we start with the CPU implementation:

function laplacian_2d_loops!(Df,f)
    Df .= 0
    for j in 2:size(f,2)-1, i in 2:size(f,1)-1
        @inbounds Df[i,j] = -4*f[i,j] + (f[i+1,j] + f[i-1,j] + f[i,j+1] + f[i,j-1])
    end
end

# Some test data (array of 100 MB in single precision)

sz = (5000,5000)
f = [Float32(i^2 + j^2) for i = (1:sz[1]) .- 2500, j = (1:sz[2]) .- 2500];

Df_ref = zeros(sz);
Df_ref[2:end-1,2:end-1] .= 4;
Df = similar(f);

# Benchmark this function

@btime laplacian_2d_loops!(Df,f)

# Check the result

@test all(Df == Df_ref)

# So the result is correct and the code runs quite fast as the
# Julia compiler handles loops efficently.
#
# Note in Julia indices do not necessarily start at 1 (this is just the default).
# See OffsetArrays.jl and StarWarsArrays.jl. https://github.com/giordano/StarWarsArrays.jl
# Julia provides the function axes to query all valid indices.
# The following code is therefore more robust and should be preferred.
# But for the sake of clarity, we assume here that all arrays are 1-based.

function laplacian_2d_loops_safe!(Df,f)
    @assert axes(f) == axes(Df)
    Df .= 0
    for j in axes(f,2)[2:end-1], i in axes(f,1)[2:end-1]
        @inbounds Df[i,j] = -4*f[i,j] + (f[i+1,j] + f[i-1,j] + f[i,j+1] + f[i,j-1])
    end
end

# This "safe" version is actually as fast as the original.

@btime laplacian_2d_loops_safe!(Df,f)
# 13.146 ms (0 allocations: 0 bytes)

# But for the sake of simplicity we assume that indices start at 1 in
# most examples.
#
# Loops are efficient on CPU, but they cannot be used on the GPU.
# Before writing explicit GPU code, note that vectorizing allows to
# write code that avoid loops and can be used both on the CPU and GPU:

function laplacian_2d_vec!(Df,f)
    Df .= 0
    @inbounds Df[2:end-1,2:end-1] = -4*f[2:end-1,2:end-1] +
        (
            f[3:end,2:end-1] +
            f[1:end-2,2:end-1] +
            f[2:end-1,3:end] +
            f[2:end-1,1:end-2]
        )
    return nothing
end

@btime laplacian_2d_vec!(Df,f)

f_d = cu(f);
Df_d = similar(f_d);
@btime CUDA.@sync laplacian_2d_vec!(Df_d,f_d)

# While the code is correct, we are creating unnecessary copies of the arrays
# which can be avoided using @view:

function laplacian_2d_vec_view!(Df,f)
    Df .= 0
    @inbounds Df[2:end-1,2:end-1] = -4*(@view f[2:end-1,2:end-1]) +
        (
            (@view f[3:end,2:end-1]) +
            (@view f[1:end-2,2:end-1]) +
            (@view f[2:end-1,3:end]) +
            (@view f[2:end-1,1:end-2])
        )
    return nothing
end

@btime laplacian_2d_vec_view!(Df,f)

@btime CUDA.@sync laplacian_2d_vec_view!(Df_d,f_d)

# Note that, e.g. `@view f[2:end-1,2:end-1]` does not create a temporary copy of the array, but adding two arrays `A` and `B` does create a temporary array with their sum (which is not good for performance).

# Broadcasting is another way to make code run on the GPU and CPU:

function laplacian_2d(f,fc,i,j) # fc is just f[i,j]
    if (1 < i < size(f,1)) && (1 < j < size(f,2))
        return @inbounds -4*fc + (f[i+1,j] + f[i-1,j] + f[i,j+1] + f[i,j-1])
    else
        return zero(eltype(f))
    end
end

# Broadcasting on the CPU is faster here than the vectorized approach

Df = @btime laplacian_2d.(Ref(f),f,axes(f,1),axes(f,2)');

# Broadcasting on the GPU is also a bit faster than the vectorized approach

Df_d = @btime CUDA.@sync laplacian_2d.(Ref(f_d),f_d,axes(f_d,1),axes(f_d,2)');


# [Kernel Abstractions](https://juliagpu.github.io/KernelAbstractions.jl/stable/examples/naive_transpose/) is a library to allows us to write kernels on the
# GPU without vendor specific APIs. Currently it supports NVIDIA CUDA, AMD ROCm GPU, Intel OneAPI and Apple Metal beside multithreading on the CPU.

@kernel function KA_laplacian_2d_kernel!(Df,f)
    i, j = @index(Global, NTuple)
    if (1 < i < size(f,1)) && (1 < j < size(f,2))
        @inbounds Df[i,j] = -4*f[i,j] + (f[i+1,j] + f[i-1,j] + f[i,j+1] + f[i,j-1])
    else
        @inbounds Df[i,j] = 0
    end
end

# The following code launches this kernel

function KA_laplacian_2d(f_d)
    Df_d = similar(f_d)
    backend = get_backend(f_d)
    ## groups in KernelAbstractions corresponds to blocks in CUDA
    groupsize = KernelAbstractions.isgpu(backend) ? 256 : 1024
    kernel! = KA_laplacian_2d_kernel!(backend, groupsize)
    kernel!(Df_d, f_d, ndrange = size(f_d))
    KernelAbstractions.synchronize(backend)
    return Df_d
end

# If julia is started, for example, with `julia -t 16` then 16 threads are used.
# The default is one thread.

using Base.Threads
@show Threads.nthreads()

# on CPU (possibly using multiple threads)

Df = @btime KA_laplacian_2d(f);

@test all(Df == Df_ref)

# on GPU

Df_d = @btime KA_laplacian_2d(f_d);

@test all(Array(Df_d) == Df_ref)

# If you want to target only CUDA hardware, we can use [CUDA.jl](https://cuda.juliagpu.org/stable/tutorials/introduction/#Writing-your-first-GPU-kernel)
# directly.

function cuda_laplacian_2d!(Df, f)
    index_i = (blockIdx().x - 1) * blockDim().x + threadIdx().x
    stride_i = gridDim().x * blockDim().x
    index_j = (blockIdx().y - 1) * blockDim().y + threadIdx().y
    stride_j = gridDim().y * blockDim().y

    for j = index_j:stride_j:size(f,2)
        for i = index_i:stride_i:size(f,1)
            if (1 < i < size(f,1)) && (1 < j < size(f,2))
                @inbounds Df[i,j] = -4*f[i,j] + (f[i+1,j] + f[i-1,j] + f[i,j+1] + f[i,j-1])
            else
                @inbounds Df[i,j] = 0
            end
        end
    end
    return
end

function cuda_launch_laplacian_2d!(Df_d, f_d)
    kernel = @cuda launch=false cuda_laplacian_2d!(Df_d, f_d)
    config = launch_configuration(kernel.fun)
    tx = min(size(f_d, 1), 32)
    ty = min(size(f_d, 2), config.threads ÷ tx)
    threads = (tx, ty)
    blocks = cld.(size(f_d), threads)
    CUDA.@sync begin
         kernel(Df_d, f_d; threads, blocks)
    end
    return Df_d
end

Df_d = similar(f_d);

@btime cuda_launch_laplacian_2d!(Df_d, f_d);

@test all(Array(Df_d) == Df_ref)

# Overall Kernel Abstractions and CUDA.jl provide the best performance on GPUs.
# Kernel Abstractions has the additional benefit of being vendor neural and
# works also on mutiple threads on the CPU.

