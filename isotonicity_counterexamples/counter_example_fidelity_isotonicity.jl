using RepeaterPlacement
using QuantumPathfinding
using QuantumNetworkRecipes
using Printf

##

cost_fct = QuantumPathfinding.create_depolarizing_swapasap_cost_function(
    link_fidelity=0.96,
    coherence_time=10.0,
    positive_skr_only=false,
    return_extra_info=true,
    num_samples=1E6
)

##

path1 = Path([1, 2, 3], [1.0, 130.0])
fidelity_1 = cost_fct(path1)[2][:end_to_end_fidelity]
fidelity_1_error = cost_fct(path1)[2][:end_to_end_fidelity_error]

@printf("Fidelity of p1:     \t%.8f +- %.8f\n", fidelity_1, fidelity_1_error)


path2 = Path([1, 2, 3], [135.0, 1.0])
fidelity_2 = cost_fct(path2)[2][:end_to_end_fidelity]
fidelity_2_error = cost_fct(path2)[2][:end_to_end_fidelity_error]

@printf("Fidelity of p2:     \t%.8f +- %.8f\n", fidelity_2, fidelity_2_error)

e = Path([3, 4], [1.0])
path1_extended = path1 + e
fidelity_1_ext = cost_fct(path1_extended)[2][:end_to_end_fidelity]
fidelity_1_ext_error = cost_fct(path1_extended)[2][:end_to_end_fidelity_error]

@printf("Fidelity of p1 + e: \t%.8f +- %.8f\n", fidelity_1_ext, fidelity_1_ext_error)

path2_extended = path2 + e
fidelity_2_ext = cost_fct(path2_extended)[2][:end_to_end_fidelity]
fidelity_2_ext_error = cost_fct(path2_extended)[2][:end_to_end_fidelity_error]

@printf("Fidelity of p2 + e: \t%.8f +- %.8f\n", fidelity_2_ext, fidelity_2_ext_error)
