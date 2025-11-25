struct NodeAddition
    node::Int
    index::Int
end

function apply_mutation(nodes::Vector{Int}, mutation::NodeAddition)
    i = mutation.index
    [nodes[1:i-1]; mutation.node; nodes[i:end]]
end

"Return whether `addition` might be good to apply to `path_nodes`."
function is_good_addition(addition::NodeAddition, path_nodes::Vector{Int}, graph::SimpleWeightedGraph)
    # Check two neighbors as well?
    i = addition.index
    dist1 = get_weight(graph, path_nodes[i-1], addition.node)
    dist2 = get_weight(graph, addition.node, path_nodes[i])
    dist3 = get_weight(graph, path_nodes[i-1], path_nodes[i])
    max(dist1, dist2) < dist3
end

function node_additions(path_nodes::Vector{Int}, graph::AbstractSimpleWeightedGraph;
                        require_edges=true, require_good=false)
    additions = []
    for node in 1:nv(graph)
        node in path_nodes && continue
        for i in 2:length(path_nodes)
            if require_edges && !(has_edge(graph, path_nodes[i-1], node) && has_edge(graph, node, path_nodes[i]))
                continue
            end
            addition = NodeAddition(node, i)
            if require_good && !is_good_addition(addition, path_nodes, graph)
                continue
            end
            push!(additions, addition)
        end
    end
    additions
end

struct NodeRemoval
    index::Int
end

function apply_mutation(path_nodes::Vector{Int}, mutation::NodeRemoval)
    i = mutation.index
    [path_nodes[1:i-1]; path_nodes[i+1:end]]
end

function node_removals(path_nodes::Vector{Int}, graph::AbstractSimpleWeightedGraph;
                       require_edge=true)
    indices = collect(2:length(path_nodes)-1)
    if require_edge
        filter!(i -> has_edge(graph, path_nodes[i-1], path_nodes[i+1]), indices)
    end
    map(NodeRemoval, indices)
end

struct SubpathReversal
    start_index::Int
    end_index::Int
end

function apply_mutation(path_nodes::Vector{Int}, mutation::SubpathReversal)
    i = mutation.start_index
    j = mutation.end_index
    [path_nodes[1:i-1]; reverse(path_nodes[i:j]); path_nodes[j+1:end]]
end

function subpath_reversals(path_nodes::Vector{Int}, graph::AbstractSimpleWeightedGraph;
                           require_edges=true, require_good=false)
    reversals = []
    for i in 2:length(path_nodes)-2
        for j in i+1:length(path_nodes)-1
            if require_edges && !(has_edge(graph, path_nodes[i-1], path_nodes[j]) && has_edge(graph, path_nodes[i], path_nodes[j+1]))
                continue
            end
            if require_good
                old_sum = get_weight(graph, path_nodes[i-1], path_nodes[i]) + get_weight(graph, path_nodes[j], path_nodes[j+1])
                new_sum = get_weight(graph, path_nodes[i-1], path_nodes[j]) + get_weight(graph, path_nodes[i], path_nodes[j+1])
                new_sum >= old_sum && continue
            end
            push!(reversals, SubpathReversal(i, j))
        end
    end
    reversals
end

function safe_rand(set)
    isempty(set) ? nothing : rand(set)
end

"""
    mutate_path_basic(path::Path, graph::AbstractSimpleWeightedGraph)

Return a random mutation of `path`. If it can't be mutated, then return it unchanged.

This assumes `path` is simple, meaning nodes are never repeated.
It also assumes `path` contains at least two nodes.
The two endpoints are always preserved.
"""
function mutate_path_basic(path::Path, graph::AbstractSimpleWeightedGraph)
    addition = safe_rand(node_additions(path.nodes, graph))
    removal = safe_rand(node_removals(path.nodes, graph))
    mutations = filter(x -> !isnothing(x), [addition, removal])
    mutation = safe_rand(mutations)
    isnothing(mutation) && return path
    new_nodes = apply_mutation(path.nodes, mutation)
    Path(new_nodes, graph)
end

function mutate_path_basic2(path::Path, graph::AbstractSimpleWeightedGraph)
    addition = safe_rand(node_additions(path.nodes, graph))
    removal = safe_rand(node_removals(path.nodes, graph))
    reversal = safe_rand(subpath_reversals(path.nodes, graph))
    mutations = filter(x -> !isnothing(x), [addition, removal, reversal])
    mutation = safe_rand(mutations)
    isnothing(mutation) && return path
    new_nodes = apply_mutation(path.nodes, mutation)
    Path(new_nodes, graph)
end

"""
    mutate_path_smart(path::Path, graph::AbstractSimpleWeightedGraph)

Like `mutate_path_basic`, but tries to find a good mutation.

This only inserts nodes in possibly good places and can also reverse subarrays
of nodes when it might be good.
"""
function mutate_path_smart(path::Path, graph::AbstractSimpleWeightedGraph)
    additions = node_additions(path.nodes, graph; require_good=true)
    removals = node_removals(path.nodes, graph)
    reversals = subpath_reversals(path.nodes, graph; require_good=true)
    mutations = [additions; removals; reversals]
    mutation = safe_rand(mutations)
    isnothing(mutation) && return path
    new_nodes = apply_mutation(path.nodes, mutation)
    Path(new_nodes, graph)
end
