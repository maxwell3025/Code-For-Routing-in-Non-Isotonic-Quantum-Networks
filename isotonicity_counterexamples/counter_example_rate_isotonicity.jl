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

n = 10
p = 1.0
path1 = Path(Vector(1:n), fill(p, n - 1))
rate_1 = cost_fct(path1)[2][:rate]
rate_1_error = cost_fct(path1)[2][:rate_error]

@printf("Rate of p1:     \t%.8f +- %.8f\n", rate_1, rate_1_error)

q = 1.4
path2 = Path([1, n], [q])
rate_2 = cost_fct(path2)[2][:rate]
rate_2_error = cost_fct(path2)[2][:rate_error]

@printf("Rate of p2:     \t%.8f +- %.8f\n", rate_2, rate_2_error)

e = Path([n, n+1], [q])
path1_extended = path1 + e
rate_1_ext = cost_fct(path1_extended)[2][:rate]
rate_1_ext_error = cost_fct(path1_extended)[2][:rate_error]

@printf("Rate of p1 + e: \t%.8f +- %.8f\n", rate_1_ext, rate_1_ext_error)

path2_extended = path2 + e
rate_2_ext = cost_fct(path2_extended)[2][:rate]
rate_2_ext_error = cost_fct(path2_extended)[2][:rate_error]

@printf("Rate of p2 + e: \t%.8f +- %.8f\n", rate_2_ext, rate_2_ext_error)