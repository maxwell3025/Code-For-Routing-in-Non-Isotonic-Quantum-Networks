"Select a path from `population` with probability proportional to its weight."
function select_parent(population, weights)
    sample = rand() * sum(weights)
    index = searchsortedfirst(cumsum(weights), sample)
    population[index]
end

"Make a path simple by removing loops from a node to itself."
function remove_loops(nodes)
    new_nodes = Int[]
    for node in nodes
        index = findfirst(isequal(node), new_nodes)
        isnothing(index) || deleteat!(new_nodes, index:length(new_nodes))
        push!(new_nodes, node)
    end
    new_nodes
end

"Return a vector of all valid ways to recombine two paths, encoded as pairs of indices (i, j)."
function all_recombinations(nodes1, nodes2, graph)
    recombinations = []
    for i in 1:length(nodes1)-1
        for j in 2:length(nodes2)
            if has_edge(graph, nodes1[i], nodes2[j])
                push!(recombinations, (i, j))
            end
        end
    end
    recombinations
end

"Concatenate a random prefix of `parent1` with a random suffix of `parent2`, removing loops."
function recombine(parent1, parent2, graph)
    recombinations = all_recombinations(parent1.nodes, parent2.nodes, graph)
    # I think this is impossible but just in case
    isempty(recombinations) && return parent1
    i, j = rand(recombinations)
    path_nodes = [parent1.nodes[1:i]; parent2.nodes[j:end]]
    nodes_without_duplicates = remove_loops(path_nodes)
    Path(nodes_without_duplicates, graph)
end

"Select two parents and return a child path, possibly with a mutation."
function make_child(population, weights, graph, mutation_rate, mutation_fn)
    parent1 = select_parent(population, weights)
    parent2 = select_parent(population, weights)
    child = recombine(parent1, parent2, graph)
    if rand() < mutation_rate
        child = mutation_fn(child, graph)
    end
    child
end

"""
    genetic_algorithm(cost_fn, graph, start_node, end_node;
                      population_size=25, num_generations=20,
                      selection_temp=0.5, mutation_rate=0.75,
                      mutation_fn=mutate_path_basic, kwargs...)

Find a low-cost path using a genetic algorithm.

# Arguments
- `cost_fn`: The cost function to minimize. Should be a function of type
    `Path -> Tuple{Float64, Any}`.
- `graph`: The graph of available nodes.
- `start_node`: The path's start node.
- `end_node`: The path's end node.
- `population_size=25`: The number of paths per generation.
- `num_generations=20`: The number of generations to run for.
- `selection_temp=0.5`: The temperature for randomly selecting paths to
    reproduce. A lower temperature makes better paths more likely to be
    selected. A higher temperature increases diversity. Should be non-negative.
- `mutation_rate=0.75`: How often children acquire a mutation. Should be
    between 0 and 1.
- `mutation_fn=mutate_path_basic`: How to mutate children. Should be a function
    of type `(Path, AbstractSimpleWeightedGraph) -> Path`.
"""
function genetic_algorithm(cost_fn, graph, start_node, end_node;
                           population_size=25, num_generations=20,
                           selection_temp=0.5, mutation_rate=0.75,
                           mutation_fn=mutate_path_basic, kwargs...)
    initial_path, _, _ = naive_bfs(cost_fn, graph, start_node, end_node)
    population = [initial_path for _ in 1:population_size]
    # gens = []
    for _ in 1:num_generations
        costs = [first(cost_fn(path)) for path in population]
        # push!(gens, collect(zip(costs, population)))
        weights = [exp(-cost / selection_temp) for cost in costs]
        population = [make_child(population, weights, graph, mutation_rate, mutation_fn) for _ in 1:population_size]
    end
    # push!(gens, [(first(cost_fn(path)), path) for path in population])
    # gens
    best_cost, index = findmin(first ∘ cost_fn, population)
    population[index], best_cost
end
