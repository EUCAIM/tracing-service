# tracing-service

This service is used to log certain user actions on a platform.
It stores them in an immutable database, in our case ImmuDB.

## Functionality

Tracing web service exposes a rest API.
The API specification can be found in the [openapi.json](./openapi.json) file.

## Data storage

We opted for Codenotary's ImmuDB to store the data.
However, the application is built to connect to any PostgreSQL database.
It uses a generic Python driver, psycopg.
 

### Docker image UID and GID

- when running in k8s, check the UID and GID of the user in the docker image is you want to enable "runAsNonRoot"

```
    # Create a stopped container
    cid=$(podman create immudb:latest)

    # Copy the passwd file to your current host directory
    podman cp $cid:/etc/passwd /tmp/passwd

    # Read the file to find the user's UID
    grep immu /tmp/passwd 

    # Clean up the dummy container
    podman rm $cid
```

## Settings

Our webservice stores the settings in two different places.
For the normal application settings, check the example in the source code directory [app/resources/settings.yaml](app/resources/settings.yaml).
You can find a short description of the fields in the aforementioned file.


## Building/usage

The application is written in Python, and uses FastAPI to handle the requests. 
There is no need to build the application.
Start by cloning this repository:
```
    git clone https://github.com/EUCAIM/tracing-service
```

Navigate to the newly created application directory and prepare the virtual environment:
```
    cd tracing-service
    # Install python venv if not already on the system, e.g. for ubuntu/debian use the following:
    apt-get install python3-venv

    # create a new virtual env inside the tracing service folder
    python3 -m venv .venvg-service-settings.yaml \
       -v ~/workspace/eucaim/tracing-service-settings-dev.yaml:/opt/tracing/tracing-service-settings.yaml:ro \
       tracing-service:$TRACING_SERVICE_VERSION 
```

    # activate the virtual env
    source .venv/bin/activate
```

With the virtual environment in place and active, install dependencies (using poetry in our case):
```
    # First install poetry
    pip3 install poetry

    # Install dependencies
    poetry install
```

Now we can launch the app (we are using a file to store the sensitive information, with its path passed to the application via the __TRACING_APP_SETTINGS_SECRET__ env variable):
```
    
    TRACING_APP_SETTINGS=<path to YAML with normal settings> TRACING_APP_SETTINGS_SECRET=<path to YAML with secrets> poetry run uvicorn app.main:app --reload --port 10000

```

When you are done, you can deactivate the virtual env by running:
```
    deactivate
```

### Testing

The folder [tests](./tests/) contains the [integration](./tests/integration/) and [unit](./tests/unit/) tests.
Both use pytest and pytest-async.
The best way 


### Docker container

We offer the option to use our web service in a Docker container.

First, let's get the version dynamically:app/resources/settings.yaml
```
    export TRACING_SERVICE_VERSION=$(python3 -c 'import tomllib; print(tomllib.load(open("pyproject.toml", "rb"))["project"]["version"])')
```

Next, we can create a Docker image by running the following command:

```
    docker build --tag tracing-service:$TRACING_SERVICE_VERSION -f Dockerfile .
```

Once built, you can launch a container in the background like this:
```
    export TRACING_DATABASE__PASSWORD=<the_non_admin_users's_password>
    export TRACING_SETTINGS_FILE=<your_path_to_settings>

    docker run -d --name tracing-service -p 8080:8080 -e TRACING_DATABASE__PASSWORD=$TRACING_DATABASE__PASSWORD \
       -e TRACING_APP_SETTINGS=/opt/tracing/tracing-service-settings.yaml \
       -v ~/workspace/eucaim/tracing-service-settings-dev.yaml:/opt/tracing/tracing-service-settings.yaml:ro \
       tracing-service:$TRACING_SERVICE_VERSION 
```

## LICENSE

See the [LICENSE](./LICENSE) file in the root of the repository.
