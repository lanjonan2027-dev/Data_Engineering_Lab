# JupyterLab image for the BDE 5253 labs (Python 3.11).
# Built ONCE (by the instructor) and copied to every lab machine with docker save / docker load.
# It contains no user ID: docker-compose.yml starts it as the logged-in student's UID/GID,
# so files written into the project folder always belong to that student.
#
# No apt-get step: campus networks may block plain-HTTP Debian mirrors, and the labs need
# nothing from apt (use `docker exec -it shopkart-postgres psql ...` for psql, and git on the host).
# Only pip is used, which downloads over HTTPS.
FROM python:3.11-slim

ENV PIP_DEFAULT_TIMEOUT=120 PIP_NO_CACHE_DIR=1
COPY requirements.txt /tmp/requirements.txt
RUN pip install -r /tmp/requirements.txt

# A home directory any UID can write to (Jupyter keeps its settings and runtime files there).
RUN mkdir -p /home/student/work && chmod 1777 /home/student
ENV HOME=/home/student USER=student LOGNAME=student

WORKDIR /home/student/work
EXPOSE 8888

CMD ["sh", "-c", "jupyter lab --ip=0.0.0.0 --port=8888 --no-browser --ServerApp.token=\"$JUPYTER_TOKEN\" --ServerApp.root_dir=/home/student/work"]
