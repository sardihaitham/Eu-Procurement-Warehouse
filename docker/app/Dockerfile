# One image for both the ingestion script and dbt.
# Only the Python dependencies are baked in. The project files are mounted at /app
# by docker-compose.yml, so changing a file on your computer takes effect immediately.
# Python 3.13: the newest Python versions are not supported by dbt yet.
FROM python:3.13-slim

ENV PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    DBT_SEND_ANONYMOUS_USAGE_STATS=false

WORKDIR /app

# git is not needed to build this project, but `dbt debug` checks for it and reports an error without it.
RUN apt-get update \
 && apt-get install -y --no-install-recommends git \
 && rm -rf /var/lib/apt/lists/*

COPY requirements.txt /tmp/requirements.txt
RUN pip install -r /tmp/requirements.txt

# No default command: docker-compose.yml sets one per service.
