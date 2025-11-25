using Test
using QuantumPathfinding
using QuantumNetworkRecipes, RepeaterPlacement

@testset "cost function" begin
    include("test_cost_function.jl")
end

@testset "pathfinding algorithms" begin
    include("test_pathfinding_algorithms.jl")
end