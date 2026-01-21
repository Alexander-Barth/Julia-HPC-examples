# This scripts illustrates how to use multithreading in julia with a local
# storage for every tasks

# See also
# https://docs.julialang.org/en/v1/manual/multi-threading/#Using-@threads-without-data-races
# https://julialang.org/blog/2023/07/PSA-dont-use-threadid/
# https://github.com/JuliaFolds2/OhMyThreads.jl
# https://discourse.julialang.org/t/pattern-for-managing-thread-local-storage/54023
# https://discourse.julialang.org/t/no-more-threadid-indexing-thread-local-storage/131535

using BenchmarkTools
using Base.Threads
using Test

function sophisticated_computation!(temp,input,output)
    # use temporary storage
    @inbounds for i in eachindex(output)
        temp[i] = input[i]
        for j = 1:100
            temp[i] = cos(temp[i])
        end
    end

    # compute output
    @inbounds for i in eachindex(output)
        output[i] = temp[i] + input[i]
    end
    return nothing
end


function serial!(temp, array_in, array_out)
    # axes(array_in,1) is the same as 1:size(array_in,1)
    # but it works also if the array does not start at 1
    for j in axes(array_in,2)
        for i in axes(array_in,1)
            # a view does not copy data
            input = @view array_in[i,j,:]
            output = @view array_out[i,j,:]
            sophisticated_computation!(temp,input,output)
        end
    end
end

function threaded_tasks!(array_in, array_out)
    # all indices over which to iterate
    # CartesianIndices allows to "fuse" to indices, for example
    # array_in[1,2,3] == array_in[CartesianIndex(1,2),3]
    I = CartesianIndices((axes(array_in,1),axes(array_in,2)))

    # Split the work over all threads
    # What happens if length(I) is not exactly divisible by nthreads()?
    # Check with: collect(Iterators.partition(1:10,3))
    # cld: ceiling division (necessary if length(I) < nthreads())
    chunks = Iterators.partition(I,cld(length(I),nthreads()))

    # for every element of chunks start a task with its own local memory (temp)
    tasks = map(chunks) do chunk
        @spawn begin
            temp = zeros(size(array_in,3))

            for ij in chunk
                input = @view array_in[ij,:]
                output = @view array_out[ij,:]
                sophisticated_computation!(temp,input,output)
            end
        end
    end
    # wait that all tasks have finished
    fetch.(tasks)
    return nothing
end


function threaded_tls!(array_in, array_out)
    # all indices over which to iterate
    # CartesianIndices allows to "fuse" to indices, for example
    # array_in[1,2,3] == array_in[CartesianIndex(1,2),3]
    I = CartesianIndices((axes(array_in,1),axes(array_in,2)))

    @threads for ij in I
        temp = get!(task_local_storage(), :temp) do
            zeros(size(array_in,3))
        end::Vector{Float64}

        input = @view array_in[ij,:]
        output = @view array_out[ij,:]
        sophisticated_computation!(temp,input,output)
    end
    return nothing
end


function threaded_wrong!(array_in, array_out)
    I = CartesianIndices((axes(array_in,1),axes(array_in,2)))

    temp_all = zeros(size(array_in,3),nthreads())
    @threads for ij in I
        # wrong!
        temp = @view temp_all[:,threadid()]

        input = @view array_in[ij,:]
        output = @view array_out[ij,:]
        sophisticated_computation!(temp,input,output)
    end
    return nothing
end



array_in = ones(100,100,1000)
array_out = zeros(100,100,1000)
array_out_ref = zeros(100,100,1000)
temp = zeros(size(array_in,3))

# always check for type instabilities
#@code_warntype serial!(temp,array_in, array_out)

# make sure the code is compiled
serial!(temp,array_in, array_out_ref)
# no allocations anymore
@info "Serial"
@time serial!(temp,array_in, array_out)
@test array_out == array_out_ref

@info "Using $(nthreads()) nthreads with tasks"
# necessarily allocates more than the serial case, but it will still be faster
threaded_tasks!(array_in, array_out)
@time threaded_tasks!(array_in, array_out)
@test array_out == array_out_ref


@info "Using $(nthreads()) nthreads with task_local_storage"
threaded_tls!(array_in, array_out)
@time threaded_tls!(array_in, array_out)
@test array_out == array_out_ref

