PY := .venv/bin/python

.PHONY: install run lan test lint seed docker demo

install:            ## create venv and install pinned deps
	python3.14 -m venv .venv && $(PY) -m pip install -r requirements-dev.txt

run:                ## API on http://localhost:8000 (docs at /docs)
	$(PY) -m uvicorn app.main:app --reload --port 8000

lan:                ## reachable from a real iPhone on the same Wi-Fi
	$(PY) -m uvicorn app.main:app --host 0.0.0.0 --port 8000

test:
	$(PY) -m pytest -q

lint:
	.venv/bin/ruff check app tests scripts

seed:               ## (re)create the demo account "Maya Lin"
	$(PY) -m scripts.seed_demo

docker:
	docker compose up --build

demo:               ## smoke the running server end to end (needs `make run`)
	$(PY) -m scripts.seed_demo && $(PY) -m scripts.demo
