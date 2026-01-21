
## Setup

This example does not need any setup

## Submitting the job

Run as:

```bash
sbatch --partition=debug --account=$SLURM_ACCOUNT job.sh script.jl
```

where you replace `$SLURM_ACCOUNT` by your account name or drop this parameter if this is not necessary for your cluster.


## After all what is a thread or a task?


* Task: An unit of work (the question ``what needs to be done?``).
* Thread: A sequence of instructions managed by the operating system that runs on a CPU core. Current CPUs have many cores, therefore many threads can be executed simulatenously (the question ``by whom``).

* For example, a large problem might be broken down into 10 000 independent tasks and each of your 10 threads excecutes 1000 tasks.

A task is like a "recipe" and the thread is like a "cook" that that follows the recipe.

``` julia
function threaded_wrong!(array_in, array_out)
    I = CartesianIndices((axes(array_in,1),axes(array_in,2)))

    temp_all = zeros(size(array_in,3),nthreads())
    @threads for ij in I
        # wrong!
        temp = @view temp_all[:,threadid()]
        # use this instead
        # temp = get!(task_local_storage(), :temp) do
        #     zeros(size(array_in,3))
        # end::Vector{Float64}

        input = @view array_in[ij,:]
        output = @view array_out[ij,:]
        sophisticated_computation!(temp,input,output)
    end
    return nothing
end
```

The issue is that one cook can start a recipe, but gets interrupted and another cook continues. The interrupted cook will eventually work on a different recipe, but he should not use any temporary ingredients that he did previously. All temporary ingredients (temporary memory) must be per recipe (running task) and not per cook (threads).
