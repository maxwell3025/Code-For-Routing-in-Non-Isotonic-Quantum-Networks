"Return the linear function `f` satisfying `f(0) = initial_temp` and `f(1) = 0`."
function linear_cooling(initial_temp)
    time -> initial_temp * (1 - time)
end

"Return the exponential function `f` satisfying `f(0) = initial_temp` and `f(1) = final_temp`."
function exp_cooling(initial_temp, final_temp)
    time -> initial_temp * ((final_temp / initial_temp) ^ time)
end

function cost_with_penalty(path, cost_fn, length_penalty)
    cost = first(cost_fn(path))
    cost >= 0 && (cost += length_penalty * length(path))
    cost
end

# struct AnnealingStep
#     iteration::Int
#     temp::Float64
#     path::Path
#     cost::Float64
# end

"""
    simulated_annealing(cost_fn, graph, start_node, end_node;
                        num_iterations=500, temp_fn=linear_cooling(2),
                        mutation_fn=mutate_path_basic, length_penalty=2, kwargs...)

Find a low-cost path using simulated annealing.

# Arguments
- `cost_fn`: The cost function to minimize. Should be a function of type
    `Path -> Tuple{Float64, Any}`.
- `graph`: The graph of available nodes.
- `start_node`: The path's start node.
- `end_node`: The path's end node.
- `num_iterations=500`: The amount of time to run for.
- `temp_fn=linear_cooling(2)`: The cooling schedule. Should be a function that
    takes a time between 0 and 1 and returns a temperature.
- `mutation_fn=mutate_path_basic`: How to generate candidate neighbors of the
    current path. Should be a function of type
    `(Path, AbstractSimpleWeightedGraph) -> Path`.
- `length_penalty=2`: How much to penalize paths with too many edges.
"""
function simulated_annealing(cost_fn, graph, start_node, end_node;
                             num_iterations=500, temp_fn=linear_cooling(2),
                             mutation_fn=mutate_path_basic, length_penalty=2, kwargs...)
    path, _, _ = naive_bfs(cost_fn, graph, start_node, end_node)
    isnothing(path) && return nothing, nothing
    cost = cost_with_penalty(path, cost_fn, length_penalty)
    # steps = [AnnealingStep(0, temp_fn(0), path, cost)]
    for i in 1:num_iterations
        new_path = mutation_fn(path, graph)
        new_cost = cost_with_penalty(new_path, cost_fn, length_penalty)
        temp = temp_fn(i / num_iterations)
        cost_diff = new_cost - cost
        # The chance of accepting a worse path decreases exponentially with how much worse it is
        acceptance_prob = min(1, exp(-cost_diff / temp))
        if rand() < acceptance_prob
            path, cost = new_path, new_cost
        end
        # push!(steps, AnnealingStep(i, temp, path, cost))
    end
    # steps
    path, first(cost_fn(path))
end
