.PHONY: help playtest test balance visual release
.NOTPARALLEL:

help:
	@echo 'make playtest   Quick checks and a verified Linux build'
	@echo '                Add EXTRA="score weapon_lab video" for focused checks'
	@echo 'make test       All five headless regression suites'
	@echo 'make balance    Survival and pacing runs, plus build/Sixtrack-weapons.csv'
	@echo 'make visual     Isolated video settings tests and PNG checks'
	@echo 'make release    Full checks and benchmark, then update the Linux build'

playtest test balance visual release:
	@python3 tools/linux.py $@
