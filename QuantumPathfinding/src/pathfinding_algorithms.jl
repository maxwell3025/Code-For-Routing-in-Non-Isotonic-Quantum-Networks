function enumeration(cost_function, graph::SimpleWeightedGraph, source::Integer,
                     destination::Integer; kwargs...)
    path_finding_through_enumeration(cost_function, graph, source, destination;
                                     kwargs...)
end

"""
    function remove_unusable_edges!(g, s, t)

Removes the edges in `g` that can be safely removed without changing the set of paths from `s` to
`t`.

This algorithm uses biconnected components.

The defining property of biconnected components (BCC) is that every pair of edges within a
biconnected component coexists in some simple cycle (no repeated nodes), and there are no cycles
that span multiple BCCs.
In this algorithm, we temporarily link `s` and `t`, so every (non-trivial) path from `s` to `t` now
corresponds to a cycle.
If an edge is used in some path from `s` to `t`, it is in the same BCC as `s -> t`.
If an edge is not used any path from `s` to `t`, it is in a different BCC than `s -> t`.
Thus, we can safely remove every edge that isn't in this BCC, and we know that every remaining edge
is used in some path from `s` to `t`.
"""
function remove_unusable_edges!(g, s, t)
    has_direct_edge = Graphs.has_edge(g, s, t)
    if !has_direct_edge
        add_edge!(g, s, t)
    end
    bccs = biconnected_components(g)
    for bcc in bccs
        if !(Edge(s, t) in bcc) && !(Edge(t, s) in bcc)
            for edge in bcc
                rem_edge!(g, edge)
            end
        end
    end
    if !has_direct_edge
        rem_edge!(g, s, t)
    end
end

"""
    function grow_path_condensed(path, graph, special_nodes)

Same as `grow_path` but it skips past degree 2 nodes not in `special_nodes`.
Typically, `special_nodes` would be your set of goal nodes, since you don't want
to skip those.

# Example
If you have a graph where `A -> B -> C` and `A -> D`, if you grow the path `[A]`, you get
`[A, B, C]` and `[A, D]`
"""
function grow_path_condensed(path, graph, special_nodes)
    paths = typeof(path)[]
    for neighbor in neighbors(graph, path.nodes[end])
        prev = path.nodes[end]
        head = neighbor
        extended_path = path
        while degree(graph, head) == 2 && !(head in special_nodes) && !(head in path.nodes)
            extended_path = extended_path + Path([prev, head], graph)
            neighbor_list = neighbors(graph, head)
            next = neighbor_list[neighbor_list .!= prev][1]
            prev = head
            head = next
        end
        # Prevent loops
        if head in extended_path.nodes
            continue
        end
        extended_path = extended_path + Path([prev, head], graph)
        push!(paths, extended_path)
    end
    paths
end

"""
    path_finding_for_monotonic_costs_condensed(cost_function, graph, source, destination;
        method::PathEnumerationMethod=DepthFirstSearch(),
        upper_bound=Inf, node_sequence_guesses=Vector{Vector{eltype(graph)}}[],
        prune_edges=false, kwargs...)

This is identical to `RepeaterPlacement.path_finding_for_monotonic_costs`, but it uses
`grow_path_condensed` and removes branches before running.

Find the best path through a graph assuming only monotonicity, not isotoniciy.

Typical path finding algorithms, like (extended) Dijkstra, assume a cost function that is
both monotonic (cost(p + e) > cost(p)) and isotonic (cost(p) > cost(p') implies that
cost(p + e) > cost(p' + e)). This algorithm drops the isotonicity assumption, and as a
consequence it is unable to take some of the shortcuts that are included in e.g. Dijkstra.
Basically the only thing you can do is enumerate all the paths and choose the best one.
This algorithm does exactly that, but it enumerates in a smarter way based on monotonicity.
Each time a subpath is enumerated for which the cost is higher than the current best path,
it is discarded, as all paths based on that subpath are be worse than the current best path.

# Arguments
- `cost_function`: Function that takes a `Path` object and returns two objects:
    1. a `Float64` that represents the cost of the path;
    2. a `Dict{Symbol, Any}` that may contain extra information.
- `graph`: the `SimpleWeightedGraph` through which to find the shortest path.
- `source`: the source node.
- `destination`: the destination node.

# Returns
- `path`: the shortest path from `source` to `destination`, as a `Path` object.
- `cost`: the cost of the path.
- `cache`: a `Dict{Symbol, Any}` that may contain extra information provided by
    `cost_function` for the shortest path.

The order in which paths are enumerated is determined by the `method` keyword argument.
The default is `DepthFirstSearch()`, which extends the longest paths first, hoping to reach
the destination node as soon as possible and allow for early pruning of bad paths.

If an upper bound on the cost of the best path is known a priori, it can be passed as the
`upper_bound` keyword argument. This will allow the algorithm to discard paths early on.
However, if the upper bound is set lower than the actual cost of the best path,
the algorithm will fail to find a path.
In that case, it returns `nothing, nothing`.

An upper bound can also be provided implicitly by providing guesses for good paths.
These should be passed as a vector of `Vector{eltype(graph)}`, where each inner vector is a
different guess represented as a sequence of nodes to be traversed by the path.
For each of the guesses, the cost function is automatically calculated.
Then, the most stringent upper bound provided by the `upper_bound` keyword and these guesses
is used as the real upper bound in path finding.

If the keyword argument `prune_edges` is set to `true`, the graph is pruned before path
finding commences. This means that all edges with a cost higher than the upper bound are
removed from the graph. Moreover, each time the upper bound is updated, the graph is pruned
again. This can result in a significant speedup, but the method assumes that the cost of
a path consisting of a single edge grows monotonically with the weight of that edge.
This may not be true for every cost function, and hence the default value of `prune_edges`
is `false`.
"""
function path_finding_for_monotonic_costs_condensed(cost_function, graph, source, destination;
        method::PathEnumerationMethod=DepthFirstSearch(),
        upper_bound=Inf, node_sequence_guesses=Vector{Vector{eltype(graph)}}[],
        prune_edges=false, kwargs...)

    graph = deepcopy(graph)
    remove_unusable_edges!(graph, source, destination)

    valid_guesses = filter(node_sequence_guesses) do n
        (first(n) == source && last(n) == destination) ||
            (first(n) == destination && last(n) == source)
    end
    path_guesses = Path[]
    for guess in valid_guesses
        try push!(path_guesses, Path(guess, graph))
        catch e
            e isa ArgumentError && continue
            rethrow(e)
        end
    end
    path_guess_results = cost_function.(path_guesses; kwargs...)
    path_guess_costs = first.(path_guess_results)
    upper_bounds = vcat(path_guess_costs, upper_bound)
    upper_bound = minimum(upper_bounds)
    prune_edges && (graph = RepeaterPlacement.prune_graph(graph, cost_function, upper_bound; kwargs...))
    paths = RepeaterPlacement.PathQueue(method)
    initial_path = Path([source], graph)
    initial_cost = -Inf
    enqueue!(paths, initial_path, initial_cost)
    final_paths = PriorityQueue{Path, Float64}()
    caches = Dict{Path, Dict{Symbol, Any}}()
    while !isempty(paths)
        p, c = dequeue_pair!(paths)
        c > upper_bound && continue
        for path in grow_path_condensed(p, graph, Set([destination]))
            cost, cache = cost_function(path; kwargs...)
            cost > upper_bound && continue
            if path.nodes[end] == destination
                upper_bound = cost
                prune_edges && (
                    graph = prune_graph(graph, cost_function, upper_bound; kwargs...))
                enqueue!(final_paths, path, cost)
                caches[path] = cache
                continue
            end
            enqueue!(paths, path, cost)
        end
    end
    if isempty(final_paths)
        isempty(path_guesses) && return nothing, nothing, nothing
        index_best_guess = argmin(path_guess_costs)
        best_guess_path = path_guesses[index_best_guess]
        best_guess_cost = path_guess_costs[index_best_guess]
        best_guess_cache = path_guess_results[index_best_guess][2]
        return best_guess_path, best_guess_cost, best_guess_cache
    end
    # isempty(final_paths) && throw(ErrorException)
    path, cost = dequeue_pair!(final_paths)
    cache = caches[path]
    path, cost, cache
end

"""
    dfs(cost_function, graph::SimpleWeightedGraph, source::Integer, destination::Integer; kwargs...)

Searches for the shortest path to the destination using depth-first search.

This function is a wrapper around `path_finding_for_monotonic_costs`.

# Arguments
- `cost_function`: a function that take a path and returns the cost and some metadata.
- `graphs`: the graph to search through.
- `source`: the node to search from.
- `destination`: the node to search for.

# Returns
- a tuple `(path, cost, cache)` where
`path` is the shortest path,
`cost` is the cost of that path, and
`cache` is the metadata associated with that path
"""
function dfs(cost_function, graph::SimpleWeightedGraph, source::Integer,
             destination::Integer; kwargs...)
    path_finding_for_monotonic_costs_condensed(cost_function, graph, source, destination;
                                     method=DepthFirstSearch(), kwargs...)
end

"""
    bfs(cost_function, graph::SimpleWeightedGraph, source::Integer, destination::Integer; kwargs...)

Searches for the shortest path to the destination using breadth-first search.

This function is a wrapper around `path_finding_for_monotonic_costs`.

# Arguments
- `cost_function`: a function that take a path and returns the cost and some metadata.
- `graphs`: the graph to search through.
- `source`: the node to search from.
- `destination`: the node to search for.

# Returns
- a tuple `(path, cost, cache)` where
`path` is the shortest path,
`cost` is the cost of that path, and
`cache` is the metadata associated with that path
"""
function bfs(cost_function, graph::SimpleWeightedGraph, source::Integer,
             destination::Integer; kwargs...)
    path_finding_for_monotonic_costs_condensed(cost_function, graph, source, destination;
                                     method=BreadthFirstSearch(), kwargs...)
end

"""
    naive_bfs(cost_function, graph::SimpleWeightedGraph, source::Integer,
              destination::Integer; kwargs...)

Use BFS to find the path from `source` to `destination` with the fewest edges.
"""
function naive_bfs(cost_function, graph::SimpleWeightedGraph, source::Integer,
                   destination::Integer; kwargs...)
    parents = bfs_parents(graph, source)
    path_nodes = Int[]
    cur_node = destination
    while cur_node != source
        push!(path_nodes, cur_node)
        cur_node = parents[cur_node]
    end
    push!(path_nodes, source)
    reverse!(path_nodes)
    path = Path(path_nodes, graph)
    path, cost_function(path)...
end

"""
    naive_kruskal(cost_function, graph::SimpleWeightedGraph,
                  source::Integer, destination::Integer; kwargs...)

Use Kruskal's algorithm to find the path that minimizes the length of its longest edge.
"""
function naive_kruskal(cost_function, graph::SimpleWeightedGraph,
                       source::Integer, destination::Integer; kwargs...)
    mst_edges = kruskal_mst(graph)
    mst = SimpleWeightedGraph(src.(mst_edges), dst.(mst_edges), weight.(mst_edges))
    naive_bfs(cost_function, mst, source, destination)
end

"""
    naive_dijkstra(cost_function, graph::SimpleWeightedGraph, source::Integer, destination::Integer; kwargs...)

Searches for the shortest path to the destination using an incorrect simplification of Dijkstra's
algorithm.

# Arguments
- `cost_function`: a function that take a path and returns the cost and some metadata.
- `graphs`: the graph to search through.
- `source`: the node to search from.
- `destination`: the node to search for.

# Returns
- a tuple `(path, cost, cache)` where
`path` is the shortest path,
`cost` is the cost of that path, and
`cache` is the metadata associated with that path
"""
function naive_dijkstra(cost_function, graph::SimpleWeightedGraph,
                        source::Integer, destination::Integer; kwargs...)
    graph = deepcopy(graph)
    remove_unusable_edges!(graph, source, destination)

    costs = Dict()
    best_path_map = Dict(source => Path([source], graph))
    edge_set = PriorityQueue(source => 0.0)
    explored = Set()
    while !isempty(edge_set)
        node, cost = dequeue_pair!(edge_set)
        if in(node, explored)
            continue
        end
        push!(explored, node)

        best_path = best_path_map[node]
        if best_path.nodes[end] == destination
            return best_path, cost_function(best_path)...
        end
        for path in grow_path_condensed(best_path, graph, Set([destination]))
            cost, cache = cost_function(path; kwargs...)
            last_node = path.nodes[end]
            if !haskey(costs, last_node) || costs[last_node] > cost
                costs[last_node] = cost
                edge_set[last_node] = cost
                best_path_map[last_node] = path
            end
        end
    end
    return nothing, nothing
end

"""
    path_from_linear_interpolation(coords::Coordinates, start_node, end_node, num_points=10)

Create a guess for a best path between two nodes by linearly interpolating between them.

This is a technique that only works for geometric graphs, where the nodes have coordinates
associated with them instead of just edges. The guess is created by drawing a straight line
between the start and end node, and at regular intervals along that line, choosing the
nearest node to that point as the next node in the path.

# Arguments
- `coords`: a `Coordinates` object that holds the node locations.
- `start_node`: ther index of the start node of the path.
- `end_node`: the index of the end node of the path.
- `num_points`: the number of points considered on the line between the start and end node.

# Returns
- `path`: a `Path` object that represents the guess.
"""
function path_from_linear_interpolation(coords::Coordinates, start_node, end_node,
        num_points=10)
    node_list = [start_node]
    start_coord = node(coords, start_node)
    end_coord = node(coords, end_node)
    for i in 1:num_points
        next_coord_guess = start_coord + i * (end_coord - start_coord) / (num_points + 1)
        next_node_index, _ = nearest_neighbour(next_coord_guess, coords)
        next_node_index != node_list[end] && push!(node_list, next_node_index)
    end
    node_list[end] != end_node && push!(node_list, end_node)
    Path(node_list, coords)
end
