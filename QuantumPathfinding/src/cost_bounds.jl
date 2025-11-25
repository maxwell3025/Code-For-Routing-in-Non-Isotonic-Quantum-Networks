"""
    depolarizing_swapasap_chain_with_perfect_memories(suffix::Path,
        prefix::Path=Path(); coherence_time, link_fidelity, cutoff_time=nothing,
        attenuation=.2, decohere_end_nodes=false, synchronize_durations=true)

Chain obtained when all the nodes in `suffix` have perfect quantum memories
(though entanglement generation between repeaters may still be lossy and noisy).
The total path is given by concatenating `prefix` and `suffix`; the nodes in `prefix`
will still decohere with the given coherence time, except for the final node in `prefix`
which is shared with `suffix` (the "joint"), and potentially the first node in `prefix`
depending on whether `decohere_end_nodes` is true or false.
If no `prefix` is given, the total path is just `suffix` and no node will have decoherence.
"""
function depolarizing_swapasap_chain_with_perfect_memories(suffix::Path,
        prefix::Path=Path(); coherence_time, link_fidelity, cutoff_time=nothing,
        attenuation=.2, decohere_end_nodes=false, synchronize_durations=true)
    isempty(suffix) && throw(ArgumentError("Suffix must contain at least two nodes."))
    isempty(prefix) && return depolarizing_swapasap_chain(suffix;
        coherence_time=Inf, link_fidelity=link_fidelity, cutoff_time=cutoff_time,
        attenuation=attenuation, decohere_end_nodes=decohere_end_nodes,
        synchronize_durations=synchronize_durations)
    ptot = prefix + suffix
    end_node_coherence_time = decohere_end_nodes ? coherence_time : Inf
    end_node_1 = SimpleNode(NodeWithMemory{DepolarizingMemory}(end_node_coherence_time))
    end_node_2 = SimpleNode(NodeWithMemory{DepolarizingMemory}(Inf))
    repeaters_prefix =
        fill(
            SimpleNode(
                NodeWithMemory{DepolarizingMemory}(coherence_time)
            ),
            length(prefix) - 1
        )
    joint = SimpleNode(NodeWithMemory{DepolarizingMemory}(Inf))
    repeaters_suffix =
        fill(SimpleNode(NodeWithMemory{DepolarizingMemory}(Inf)), length(suffix) - 1)
    nodes = [end_node_1; repeaters_prefix; joint; repeaters_suffix; end_node_2]
    attempt_durations = ptot.lengths ./ 200_000.  # speed of light in fiber ~200,000 km/s
    synchronize_durations && (attempt_durations .= maximum(attempt_durations))
    edges =
        SimpleHeraldedRecipe{WernerState}.(
            SimpleHeraldedPhysical.(
                ptot.lengths,
                10 .^ (-attenuation * ptot.lengths / 10),
                attempt_durations,
                link_fidelity
            )
        )
    isnothing(cutoff_time) ? ChainRecipe(edges, nodes, SwapASAPRestartPerState()) :
        ChainRecipe(edges, nodes, SwapASAPWithCutoff(LocalCutoffProtocol(cutoff_time)))
end

"""
    depolarizing_swapasap_chain_with_perfect_memories(length, n_reps, prefix::Path=Path();
        coherence_time, link_fidelity, cutoff_time=nothing, attenuation=.2,
        decohere_end_nodes=false, synchronize_durations=true)

A suffix is created with `n_reps` repeaters evenly spaced over the given `length`,
and `depolarizing_swapasap_chain_with_perfect_memories(suffix, prefix; ...)` is called.
"""
function depolarizing_swapasap_chain_with_perfect_memories(length, n_reps, prefix::Path=Path();
        coherence_time, link_fidelity, cutoff_time=nothing, attenuation=.2,
        decohere_end_nodes=false, synchronize_durations=true)
    repeater_ids = fill(-1, n_reps)
    end_node_id = -1
    link_lengths = fill(length / (n_reps + 1), n_reps + 1)
    suffix = Path([prefix.nodes[end]; repeater_ids; end_node_id], link_lengths)
    depolarizing_swapasap_chain_with_perfect_memories(suffix, prefix; coherence_time=coherence_time,
        link_fidelity=link_fidelity, cutoff_time=cutoff_time, attenuation=attenuation,
        decohere_end_nodes=decohere_end_nodes, synchronize_durations=synchronize_durations)
end

"""
    depolarizing_swapasap_bound_from_perfect_memories(p::Path, prefix::Path=Path();
        coherence_time, link_fidelity, cutoff_time=nothing, attenuation=.2,
        positive_skr_only=true, decohere_end_nodes=false, synchronize_durations=true,
        num_samples=10_000, return_extra_info=false)

Bound the performance of a path created by contatenating `prefix` and `suffix` by assuming
all repeater nodes in `suffix` have perfect quantum memories.
"""
function depolarizing_swapasap_bound_from_perfect_memories(suffix::Path,
        prefix::Path=Path(); coherence_time, link_fidelity, cutoff_time=nothing,
        attenuation=.2, positive_skr_only=true, decohere_end_nodes=false,
        synchronize_durations=true, num_samples=10_000, return_extra_info=false)

    chain = depolarizing_swapasap_chain_with_perfect_memories(suffix, prefix;
        coherence_time=coherence_time, link_fidelity=link_fidelity, cutoff_time=cutoff_time,
        attenuation=attenuation, decohere_end_nodes=decohere_end_nodes,
        synchronize_durations=synchronize_durations)
    skr, extra_info = evaluate_chain(chain; positive_skr_only=positive_skr_only,
        num_samples=num_samples, return_extra_info=return_extra_info)
    -skr, extra_info
end

"""
    depolarizing_swapasap_bound_from_perfect_memories(length, n_reps,
        prefix::Path=Path(); coherence_time, link_fidelity, cutoff_time=nothing,
        attenuation=.2, positive_skr_only=true, decohere_end_nodes=false,
        synchronize_durations=true, num_samples=10_000, return_extra_info=false)

A suffix is created with `n_reps` repeaters evenly spaced over the given `length`,
and `depolarizing_swapasap_bound_from_perfect_memories(suffix, prefix; ...)` is called.
"""
function depolarizing_swapasap_bound_from_perfect_memories(length, n_reps,
        prefix::Path=Path(); coherence_time, link_fidelity, cutoff_time=nothing,
        attenuation=.2, positive_skr_only=true, decohere_end_nodes=false,
        synchronize_durations=true, num_samples=10_000, return_extra_info=false)
    chain = depolarizing_swapasap_chain_with_perfect_memories(length, n_reps, prefix;
        coherence_time=coherence_time, link_fidelity=link_fidelity, cutoff_time=cutoff_time,
        attenuation=attenuation, decohere_end_nodes=decohere_end_nodes,
        synchronize_durations=synchronize_durations)
    skr, extra_info = evaluate_chain(chain; positive_skr_only=positive_skr_only,
        num_samples=num_samples, return_extra_info=return_extra_info)
    -skr, extra_info
end
