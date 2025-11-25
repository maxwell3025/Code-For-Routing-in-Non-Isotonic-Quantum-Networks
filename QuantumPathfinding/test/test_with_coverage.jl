using Coverage
using Pkg

clean_folder(dirname(Base.active_project()))
Pkg.test(coverage=true)

# process '*.cov' files
coverage = process_folder(joinpath(dirname(Base.active_project()), "src"))

# Get total coverage for all Julia files
covered_lines, total_lines = @show get_summary(coverage)
println(coverage)
LCOV.writefile("coverage-lcov.info", coverage)

println("covered lines: $covered_lines")
println("total lines:   $total_lines")

if covered_lines == total_lines
    exit(0)
else
    exit(1)
end
