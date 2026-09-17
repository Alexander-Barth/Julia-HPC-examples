using MPI
using CUDA

MPI.Init()

const comm = MPI.COMM_WORLD
const root = 0
const rank = MPI.Comm_rank(comm)
const nworkers = MPI.Comm_size(comm)
    
println("Hello world, I am $(rank) of $(nworkers)")
MPI.Barrier(comm)

sendbuf = zeros(Int,10)
sendbuf .= rank

# using regular array

result = MPI.Reduce(sendbuf, +, comm; root)

if rank == root
    println("On CPU got: ",result)
    @show (nworkers * (nworkers-1)) ÷ 2
end

# using array on GPU

sendbuf_d = cu(sendbuf)
result_d = MPI.Reduce(sendbuf_d, +, comm; root)

if rank == root
    println("On GPU got: ", Array(result))
    println("Expected: ", (nworkers * (nworkers-1)) ÷ 2)

    #CUDA.versioninfo()
end


