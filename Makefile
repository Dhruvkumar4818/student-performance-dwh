# University-Wide Student Academic Performance Data Warehouse
#   make up && make load   -> start Hive, generate data, build warehouse, run DQ + queries
#   make test              -> automated checks + short summary
#   make dashboard         -> Streamlit dashboard on http://localhost:8501

ifeq ($(OS),Windows_NT)
  PY           := .venv/Scripts/python.exe
  BOOTSTRAP_PY ?= py -3.11
else
  PY           := .venv/bin/python
  BOOTSTRAP_PY ?= python3.11
endif

# Stop Git-Bash/MSYS from rewriting container paths such as /hive/01_staging.hql
export MSYS_NO_PATHCONV := 1

CONTAINER := hive4
BEELINE   := docker exec $(CONTAINER) beeline -u jdbc:hive2://localhost:10000/ -n hive --silent=true

.PHONY: help venv up wait data warehouse dq queries load test dashboard down clean

help:
	@echo "make up | load | test | dashboard | down | clean"

venv: $(PY)

$(PY):
	$(BOOTSTRAP_PY) -m venv .venv
	$(PY) -m pip install --upgrade pip
	$(PY) -m pip install -r requirements.txt

up: venv
	docker compose up -d
	$(PY) scripts/wait_for_hive.py

data: venv
	$(PY) scripts/enrich_data.py

warehouse:
	$(BEELINE) -f /hive/01_staging.hql
	$(BEELINE) -f /hive/02_warehouse.hql
	$(BEELINE) -f /hive/03_marts.hql

dq:
	$(BEELINE) -f /hive/04_dq_checks.hql

queries: venv
	$(PY) scripts/run_queries.py

load: data warehouse dq queries

test: venv
	$(PY) tests/run_tests.py

dashboard: venv
	$(PY) -m streamlit run app/dashboard.py

down:
	docker compose down

clean: down
	$(PY) -c "import shutil; shutil.rmtree('data/staging', ignore_errors=True)"
