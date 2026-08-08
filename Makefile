.PHONY: setup run test export all

setup:
	pip install -r requirements.txt
	python generate_data.py

run:
	dbt run

test:
	dbt test

export:
	python export_data.py

all: setup run test export
