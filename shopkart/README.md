# ShopKart Data Engineering Lab (BDE 5253): Labs 1-2

ShopKart is the running case study: a fictional e-commerce company whose data is the public Olist Brazilian
E-Commerce dataset. Each student runs everything on **one Linux lab machine (16 GB RAM)**, with no server access.
Docker Compose starts three services:

- **PostgreSQL 16** (`shopkart-postgres`, capped at 2 GB): ShopKart's operational (OLTP) source database.
- **JupyterLab** (`shopkart-jupyter`, capped at 4 GB): Python 3.11 with every package the course needs.
- **Exchange-rate API** (`shopkart-fx-api`, capped at 256 MB, Lab 2): an offline copy of the Frankfurter API that
  serves real BRL->INR rates and fails on purpose so retry logic can be tested. It runs on the JupyterLab image.

Lab 1 uses about 0.6 GB of RAM in the notebook and about 0.3 GB of database storage. MinIO (Lab 4) and Airflow
(Lab 7) will be added to this same `docker-compose.yml`, still within the 16 GB budget.

## Folder layout

```
shopkart/                        (any folder in the student's home, e.g. ~/shopkart)
├── archive.zip                  Olist dataset from Kaggle (copied from the lab share)
├── docker-compose.yml           PostgreSQL + JupyterLab + exchange-rate API
├── docker/jupyter/Dockerfile    JupyterLab image (built once by the instructor)
├── requirements.txt             pinned Python packages for all labs
├── .env.example                 template; setup.sh turns it into .env
├── start.sh                     students: the one command that sets up and starts everything
├── setup.sh                     one-time setup: folders + .env with your UID/GID and random passwords
├── make_student_bundle.sh       instructor: builds shopkart_student.zip (left out of the bundle)
├── check_machine.sh             checks Docker, RAM, disk, ports, images and data before the lab
├── data/
│   ├── olist/                   the 9 source CSVs (input, never modified)
│   ├── sources/                 Lab 2: files handed over by other teams (made by lab02_prepare_sources)
│   ├── raw/                     Lab 2: landed data, unchanged, one folder + manifest per batch
│   ├── state/                   Lab 2: watermarks for incremental extracts
│   ├── bronze/ silver/ gold/    Labs 5-6: Medallion layers
├── notebooks/
│   ├── lab01_load_oltp.ipynb    loads the CSVs into the shopkart_oltp schema
│   ├── lab01_profiling.ipynb    student exercise: profile the data, find and prove data-quality issues
│   ├── lab01_mds_git.ipynb      student worksheet: Modern Data Stack map + Git checks
│   ├── lab02_prepare_sources.ipynb   creates the Lab 2 source files and resets Lab 2
│   └── lab02_ingestion.ipynb    student exercise: ingest files, an API and a database into the raw zone
├── services/fx_api/             the offline exchange-rate API and its rate snapshot
├── sql/                         generated DDL and SQL scripts
├── dags/                        Airflow DAGs (Lab 7 onward)
└── logs/                        one log file per notebook run, plus findings
```

## Student steps (on the lab machine, no sudo)

Everything comes in one file, `shopkart_student.zip`: the project, the Olist data and the exchange-rate snapshot.

```bash
unzip <lab-share>/shopkart_student.zip -d ~      # creates ~/shopkart
cd ~/shopkart
./start.sh
```

`start.sh` creates your settings (`.env`), checks the machine, starts PostgreSQL, JupyterLab and the exchange-rate
API, and opens JupyterLab in the browser. The first run builds the JupyterLab image, which needs internet and takes a
few minutes (a `pull access denied for shopkart-jupyter` message before the build is expected). Later runs take
seconds. Run `./start.sh` at the start of every lab session, and `docker compose stop` at the end.

Lab 1 has three notebooks, run in this order:

1. `notebooks/lab01_load_oltp.ipynb`: loads the CSVs into PostgreSQL. Choose **Run > Run All Cells**; it finishes in
   under a minute.
2. `notebooks/lab01_profiling.ipynb`: the student exercise. Profile every table, find each table's grain, investigate
   at least 5 of the 8 data-quality problems, and record the findings with evidence. Cells marked `TODO` run without
   error until they are filled in.
3. `notebooks/lab01_mds_git.ipynb`: map ShopKart onto the Modern Data Stack and draw it, then put the project under
   Git (in the lab machine's terminal, not in JupyterLab) and tag it `lab1`. The notebook checks the Git work.

- Each notebook logs its whole run to one file: `logs/lab01_load_oltp.log` and `logs/lab01_profiling.log`.
- Submit for Lab 1: `lab01_profiling.ipynb` and `lab01_mds_git.ipynb` with outputs, plus from `logs/`:
  `lab01_profiling.log`, `lab01_profile.csv`, `lab01_student_findings.csv`, `lab01_mds_git.log`,
  `lab01_mds_map.csv`, `git_log.txt`, `git_tracked_files.txt` and `git_status.txt`.
- The generated table DDL is in `sql/lab01_shopkart_oltp_tables.sql`.
- Running the notebook again is safe: it rebuilds the `shopkart_oltp` schema and starts a new log.

### Lab 2

The Lab 2 files are already in `shopkart_student.zip`. Start the platform as usual with `./start.sh`, then try the
exchange-rate API from the terminal:

```bash
curl "http://localhost:8001/v1/2017-01-01..2017-01-31?base=BRL&symbols=INR"
```

(Students who started from the older `shopkart_lab1_starter.zip` add Lab 2 with
`unzip -o <lab-share>/shopkart_lab2_update.zip`, then `./start.sh`.)

Then run, in order:

1. `notebooks/lab02_prepare_sources.ipynb` (given): checks the database and the API, resets Lab 2, and creates the
   three source files in `data/sources/`. Run it again to restart Lab 2 from scratch.
2. `notebooks/lab02_ingestion.ipynb`: the student exercise. Land files, API responses and database extracts in
   `data/raw/` with a manifest per batch; retries with backoff; full and incremental extracts with a watermark.
   Every part ends with a check cell that prints PASS or FAIL.

Submit for Lab 2: `lab02_ingestion.ipynb` with outputs, plus `logs/lab02_ingestion.log`, `logs/lab02_manifests.csv`
and `logs/lab02_raw_tree.txt`.

### Checking the database

Check the database from a terminal:

```bash
docker exec -it shopkart-postgres psql -U shopkart -d shopkart -c '\dt shopkart_oltp.*'
```

Stop or reset at the end of the session:

```bash
docker compose stop          # pause; everything is kept for next week
docker compose down          # remove the containers; the database is kept
docker compose down -v       # remove the containers AND the database (start from empty)
```

## Instructor: preparing the lab machines

Optional when the lab machines have internet (they can build the image themselves); needed when they do not. Loading
the saved image also avoids 30 machines downloading about 1 GB each at the start of a lab.

**1. Build the images once and save them to the lab share** (on any machine with Docker and internet):

```bash
cp .env.example .env
docker compose build jupyter
docker pull postgres:16
docker save postgres:16 shopkart-jupyter:lab1 | gzip > shopkart_images_lab1.tar.gz   # about 1 GB
```

On a server where containers cannot reach the internet during a build (as on the HPC server), build with the host's
network instead of `docker compose build jupyter`:

```bash
docker build --network host -t shopkart-jupyter:lab1 -f docker/jupyter/Dockerfile .
```

Lab machines either build the image themselves on the first `docker compose up -d --build` (needs internet), or
load this saved file (step 3). `check_machine.sh` tells you which applies.

The JupyterLab image contains no user ID. Compose starts it as the logged-in student's UID/GID (from `.env`), so one
image works on every machine and the files students create belong to them.

**2. Put these files on the lab share:** `shopkart_student.zip` (see "Instructor: building the one-file student bundle") and, only for
machines without internet, `shopkart_images_lab1.tar.gz`.

**3. On each lab machine:**

```bash
gunzip -c /path/to/lab-share/shopkart_images_lab1.tar.gz | docker load
```

- **Docker without sudo:** add each student account to the `docker` group (`sudo usermod -aG docker <user>`, then log
  out and back in). Membership in that group gives root-level control of Docker on that machine, so do this only on
  lab machines, or use rootless Docker if the department requires it.
- **Docker Compose v2** is required (`docker compose`, not the old `docker-compose`).
- **Free disk:** at least 15 GB in the student's home for images, the database and the lake files.
- Run `./check_machine.sh` as a student account to confirm the machine is ready.

## Instructor: building the one-file student bundle

On the HPC server, in this project folder, once the dataset is in `data/olist/` (or `archive.zip` is here) and the
exchange-rate snapshot exists (next section):

```bash
./make_student_bundle.sh          # writes shopkart_student.zip (about 45 MB)
```

Put `shopkart_student.zip` on the lab share. It holds the project, the 9 CSV files and the snapshot under a top-level
`shopkart/` folder, and leaves out `.env`, logs, generated data, zip files and every `*_SOLUTION.ipynb`.

## Instructor: the exchange-rate snapshot (once, before Lab 2)

The offline API serves `services/fx_api/brl_inr_snapshot.json`, which you download once from the real Frankfurter API
on a machine with internet (the HPC server works), then ship with the Lab 2 files:

```bash
sudo docker compose up -d
sudo docker exec shopkart-jupyter python services/fx_api/fetch_snapshot.py   # 28 requests, under a minute
sudo docker compose restart fx-api
curl -s http://localhost:8001/health                                          # "status": "ok", about 600 days
```

Then build the student bundle (previous section), which includes the snapshot.

Without the snapshot the API still starts, but answers every request with an error that names this step.

## Instructor: running it on the HPC server instead

On a shared server where Docker needs sudo, prefix the `docker` commands with `sudo`, but still run `./setup.sh`
without sudo. The ports listen on the server's `127.0.0.1` only, so reach them from your laptop with an SSH tunnel:

```bash
ssh -N -L 8888:localhost:8888 -L 5433:localhost:5433 <user>@<server>
```

Then open <http://localhost:8888/lab> on the laptop.
