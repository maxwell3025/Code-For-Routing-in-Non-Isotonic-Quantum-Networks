fake_enumeration_internal = make_a_star_algorithm(Topological(), HeuristicMeritFunction(), true, true)
function fake_enumeration(cost_function, graph::SimpleWeightedGraph,
                          source::Integer, destination::Integer;
                          coordinates::Coordinates, coherence_time,
                          link_fidelity, kwargs...)
    results = fake_enumeration_internal(cost_function,
                                        graph,
                                        source,
                                        destination;
                                        coordinates = coordinates,
                                        coherence_time = coherence_time,
                                        link_fidelity = link_fidelity,
                                        kwargs...)
    graph_no_edge_weights = SimpleGraph(graph)
    graph_adjacency_matrix = Matrix(adjacency_matrix(graph_no_edge_weights))
    cost_estimate = monte_carlo_path_number(source, destination, Int.(graph_adjacency_matrix))
    if hasproperty(cost_function, :counter)
        cost_function.counter = round(Int, cost_estimate)
    end
    results
end
