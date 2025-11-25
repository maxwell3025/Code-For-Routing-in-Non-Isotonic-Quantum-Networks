abstract type DistanceBound end

struct StraightLine <: DistanceBound end
function get_distance_matrix(method::StraightLine, graph::SimpleWeightedGraph, coordinates::Coordinates)
    [[norm(node(coordinates, source) - node(coordinates, destination)) for destination in Graphs.vertices(graph)] for source in Graphs.vertices(graph)]
end

struct Topological <: DistanceBound end
function get_distance_matrix(method::Topological, graph::SimpleWeightedGraph, coordinates::Coordinates)
    [Graphs.dijkstra_shortest_paths(graph, vertex).dists for vertex in Graphs.vertices(graph)]
end

abstract type MeritFunction end

struct HeuristicMeritFunction <: MeritFunction end
function get_merit(merit_function::HeuristicMeritFunction, cost_function,
    path::Path, destination::Int, distance;
    link_fidelity, kwargs...)
    if path.nodes[end] == destination
        return cost_function(path)
    end

    max_num_edges = floor(Int, log(1 - 2 * 0.110029) / log((4 * link_fidelity - 1) / 3))

    function estimate_cost(n_links::Int)
        if n_links > (max_num_edges - length(path))
            return n_links, (Inf, nothing)
        end
        link_length = distance / n_links
        new_nodes = [path.nodes ; fill(-1, n_links - 1) ; destination]
        new_lengths = [path.lengths ; fill(link_length, n_links)]
        n_links, cost_function(Path(new_nodes, new_lengths))
    end

    # The invariant here is that cost_a, cost_b, and cost_c form a v-shape
    # We keep measuring the middle of the largest interval and updating our
    # v-shape until a, b, and c are consecutive, in which case cost_b is
    # obviously the minimum if cost is convex.

    a, cost_a = estimate_cost(1)
    b, cost_b = estimate_cost(2)
    if first(cost_a) <= first(cost_b)
        return cost_a
    end
    c, cost_c = estimate_cost(4)
    while first(cost_c) < first(cost_b)
        a, cost_a = b, cost_b
        b, cost_b = c, cost_c
        c, cost_c = estimate_cost(2*c)
    end
    while c - a > 2
        if b - a > c - b
            # [a, b] is the larger interval
            middle, cost_middle = estimate_cost(floor(Int, (a + b) / 2))
            if first(cost_middle) < first(cost_b)
                c, cost_c = b, cost_b
                b, cost_b = middle, cost_middle
            else
                a, cost_a = middle, cost_middle
            end
        else
            # [b, c] is the larger interval
            middle, cost_middle = estimate_cost(floor(Int, (b + c) / 2))
            if first(cost_middle) <= first(cost_b)
                a, cost_a = b, cost_b
                b, cost_b = middle, cost_middle
            else
                c, cost_c = middle, cost_middle
            end
        end
    end
    return cost_b
end

struct CoherentMeritFunction <: MeritFunction end
function get_merit(merit_function::CoherentMeritFunction, cost_function, path::Path, destination::Int, distance; coherence_time, link_fidelity, kwargs...)
    if path.nodes[end] == destination
        return cost_function(path)
    end

    cost_bound(n) = begin
        if hasproperty(cost_function, :counter)
            cost_function.counter += 1
        end
        depolarizing_swapasap_bound_from_perfect_memories(
            distance, n, path;
            coherence_time=coherence_time,
            link_fidelity=link_fidelity,
            positive_skr_only=false)
    end

    best_cost = Inf, nothing
    max_num_edges = floor(Int, log(1 - 2 * 0.110029) / log((4 * link_fidelity - 1) / 3))
    for num_reps in 0:(max_num_edges - length(path) - 1)
        current_cost = cost_bound(num_reps)
        if first(current_cost) < first(best_cost)
            best_cost = current_cost
        end
    end
    return best_cost
end

struct UtilityMeritFunction <: MeritFunction end
function get_merit(merit_function::UtilityMeritFunction, cost_function,
    path::Path, destination::Int, distance; kwargs...)
    return cost_function(path)
end

"""
Return whether `a` dominates `b`, i.e. whether `a` can be obtained from `b` by removing and
shortening edges. Every path dominates itself.
"""
function dominates(a::Path, b::Path)
    if length(a) > length(b)
        return false
    end
    b_index = 1
    for i in eachindex(a.lengths)
        if b_index - i > length(b) - length(a)
            return false
        end
        while b_index <= length(b) && a.lengths[i] > b.lengths[b_index]
            b_index += 1
        end
        if b_index > length(b)
            return false
        end
        b_index += 1
    end
    return true
end

"Return whether `prefix1`'s last node is closer to `destination` than `prefix2`'s last node."
function is_closer_to_destination(prefix1, prefix2, destination, distance_matrix)
    distance1 = distance_matrix[prefix1.nodes[end]][destination]
    distance2 = distance_matrix[prefix2.nodes[end]][destination]
    distance1 < distance2
end

"""
    generic_prefix_bounding(cost_lower_bound_fn, graph, source, destination, dominates_fn;
                            remove_unusable_edges=true, kwargs...)

Find the best path using A* with prefix bounding, with a generic cost lower bound function.

# Arguments
- `cost_lower_bound_fn`: A function that takes a prefix `p` and returns a lower bound on any path
    starting with `p` and ending at `destination`. Should be of type Path -> Float64.
- `graph`: The graph.
- `source`: The start node.
- `destination`: The end node.
- `dominates_fn`: A function of type (Path, Path) -> Bool. It should the case that
    `cost_lower_bound_fn(a) <= cost_lower_bound_fn(b)` whenever `dominates_fn(a, b)` evaluates to
    `true`, for any two prefixes `a` and `b`. Should also be cheap to compute.
- `remove_unusable_edges=true`: Whether to call `remove_unusable_edges!` on the graph before starting.
"""
function generic_prefix_bounding(cost_lower_bound_fn, graph, source, destination, dominates_fn; remove_unusable_edges=true, kwargs...)
    if remove_unusable_edges
        graph = deepcopy(graph)
        remove_unusable_edges!(graph, source, destination)
    end
    # For each prefix, store its cost lower bound and an integer rank to break ties
    # Also store whether the bound is "tight", i.e. manually computed via cost_lower_bound_fn
    queue = PriorityQueue{Tuple{Path{Vector{Float64}}, Bool}, Tuple{Float64, Int}}()
    # The only exception is the initial prefix, where we lie about the tightness of the bound to save a call to cost_lower_bound_fn
    enqueue!(queue, (Path([source], graph), true), (-Inf, 0))
    # For each repeater i, store the set of all prefixes ending at i that aren't dominated by any other prefix ending at i
    explored_sets = [Set{Path{Vector{Float64}}}() for _ in 1:nv(graph)]
    while !isempty(queue)
        (prefix, is_tight), (cost_lower_bound, rank) = dequeue_pair!(queue)
        # Skip prefix if it's dominated by another prefix ending at the same node
        explored_set = explored_sets[prefix.nodes[end]]
        if any(dominates(p, prefix) for p in explored_set)
            continue
        end
        # If possible, postpone exploring the prefix by tightening the bound
        if !is_tight
            new_cost_lower_bound = cost_lower_bound
            new_rank = rank
            new_is_tight = false
            # First try to use dominance relations to tighten the bound
            for ((prefix2, _), (cost_lower_bound2, rank2)) in queue
                if (cost_lower_bound2, rank2 + 1) > (new_cost_lower_bound, new_rank) && dominates_fn(prefix2, prefix)
                    new_cost_lower_bound = cost_lower_bound2
                    new_rank = rank2 + 1
                end
            end
            # If that failed, tighten the bound manually
            if (new_cost_lower_bound, new_rank) == (cost_lower_bound, rank)
                new_cost_lower_bound = cost_lower_bound_fn(prefix)
                new_rank = 0
                new_is_tight = true
            end
            enqueue!(queue, (prefix, new_is_tight), (new_cost_lower_bound, new_rank))
            continue
        end
        # Mark prefix as explored
        for p in explored_set
            if dominates(prefix, p)
                delete!(explored_set, p)
            end
        end
        push!(explored_set, prefix)
        if prefix.nodes[end] == destination
            return prefix, cost_lower_bound
        end
        for extension in grow_path_condensed(prefix, graph, [destination])
            if any(dominates(p, extension) for p in explored_sets[extension.nodes[end]])
                continue
            end
            enqueue!(queue, (extension, false), (-Inf, 0))
        end
    end
    nothing, nothing
end

function make_a_star_algorithm(distance_metric::DistanceBound, merit_function_algorithm::MeritFunction, prefix_bound::Bool, directionality::Bool)
    function find_path(cost_function, graph::SimpleWeightedGraph,
                       source::Integer, destination::Integer;
                       coordinates::Coordinates, coherence_time, link_fidelity,
                       kwargs...)
        distance_matrix =
            get_distance_matrix(distance_metric, graph, coordinates)
        merit_function(prefix::Path; kwargs...) = get_merit(
            merit_function_algorithm, cost_function, prefix, destination,
            distance_matrix[prefix.nodes[end]][destination];
            coherence_time=coherence_time, link_fidelity=link_fidelity)
        if directionality && x_median(coordinates, source, destination) < 0
            source, destination = destination, source
        end
        if prefix_bound
            dominates_fn(prefix1, prefix2) =
                dominates(prefix1, prefix2) &&
                is_closer_to_destination(
                    prefix1, prefix2, destination, distance_matrix)
            new_merit_function(prefix::Path; kwargs...) =
                merit_function(prefix, kwargs...)[1]
            return generic_prefix_bounding(
                new_merit_function, graph, source, destination,
                dominates_fn;
                kwargs...)
        else
            return path_finding_for_monotonic_costs_condensed(
                merit_function, graph, source, destination;
                method=WavefrontSearch(), kwargs...)
        end
    end
end

"""
Find a path using A* using a cost function that does some pre-calculations.
"""
function a_star_inconsistent(cost_function, graph::SimpleWeightedGraph, source::Integer,
                             destination::Integer; distance_metric::DistanceBound=StraightLine(), coordinates::Coordinates, link_fidelity, kwargs...)
    distance_matrix = get_distance_matrix(distance_metric, graph, coordinates)
    continuation_costs = [node == destination ? -Inf : first(get_merit(HeuristicMeritFunction(), cost_function, Path([node], graph), destination, distance_matrix[node][destination]; link_fidelity=link_fidelity))
                          for node in 1:nv(graph)]
    queue = PriorityQueue{Path, Float64}()
    enqueue!(queue, Path([source], graph), -Inf)
    while !isempty(queue)
        prefix, cost = dequeue_pair!(queue)
        if prefix.nodes[end] == destination
            return prefix, cost
        end
        for extension in grow_path_condensed(prefix, graph, [destination])
            prefix_cost, _ = cost_function(extension)
            cost = max(prefix_cost, continuation_costs[extension.nodes[end]])
            enqueue!(queue, extension, cost)
        end
    end
    nothing, nothing
end

"""
    prefix_bounding_precalculations(cost_fn, graph, source, destination; distance_metric, coordinates,
                                    choose_direction=true, kwargs...)

Prefix bounding using a pre-calculated version of `cost_lower_bound_homogenous`.

# Arguments
- `cost_fn`: The cost function to minimize.
- `graph`: The graph.
- `source`: The start node.
- `destination`: The end node.
- `distance_metric`: Algorithm for measuring minimum distance to destination.
- `coordinates`: The repeater coordinates.
- `choose_direction=true`: Whether to use heuristics to determine if it's faster to go from
    `source` to `destination` or vice versa.
"""
function prefix_bounding_precalculations(cost_fn, graph, source, destination; distance_metric::DistanceBound=StraightLine(), coordinates, choose_direction=true, link_fidelity, kwargs...)
    distance_matrix = get_distance_matrix(distance_metric, graph, coordinates)
    # We should swap source and destination before creating the cost lower bound function
    if choose_direction && clustering(coordinates, source, destination) < 0
        source, destination = destination, source
    end
    # For each repeater i, pre-calculate the cost of the ideal suffix starting at i
    lower_bounds = [i == destination ? -Inf : first(get_merit(HeuristicMeritFunction(), cost_fn, Path([i], graph), destination, distance_matrix[i][destination]; link_fidelity=link_fidelity))
                    for i in 1:nv(graph)]
    cost_lower_bound_fn(prefix) = begin
        prefix_cost = length(prefix) == 0 ? -Inf : first(cost_fn(prefix))
        max(prefix_cost, lower_bounds[prefix.nodes[end]])
    end
    dominates_fn(prefix1, prefix2) = dominates(prefix1, prefix2) && is_closer_to_destination(prefix1, prefix2, destination, distance_matrix)
    generic_prefix_bounding(cost_lower_bound_fn, graph, source, destination, dominates_fn; coordinates=coordinates, kwargs...)
end
