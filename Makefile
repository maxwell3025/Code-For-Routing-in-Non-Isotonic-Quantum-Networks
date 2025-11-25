pdf _pdf1 _pdf2:
	(cd paper && pdflatex main.tex && cd ..)

_bib:
	(cd paper && bibtex main.aux && cd ..)

figures:
	(cd paper/figures && julia --project=../.. create_figures.jl > create_figures.txt && cd ../..)

bib: pdf _bib _pdf1 _pdf2

paper: figures bib

open:
	xdg-open paper/main.pdf
