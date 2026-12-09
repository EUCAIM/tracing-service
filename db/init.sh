#!/bin/sh

while getopts "h:p:a:s:u:d:m:" opt; do
  case "$opt" in
    h) HOST="$OPTARG" ;;
    p) PORT="$OPTARG" ;;
    a) ADMIN="$OPTARG" ;;
    m) ADMIN_PASSWORD="$OPTARG" ;;
    u) USER="$OPTARG" ;;
    s) USER_PASSWORD="$OPTARG" ;;
    d) DB_NAME="$OPTARG" ;;
    *) echo "Invalid option"; exit 1 ;;
  esac
done

shift $((OPTIND - 1))  # Remove parsed options from $@

if [ -z "$HOST" ] || [ -z "$PORT" ] || [ -z "$ADMIN" ] || [ -z "$ADMIN_PASSWORD" ] || [ -z "$USER" ] || [ -z "$USER_PASSWORD" ] || [ -z "$DB_NAME" ]; then
  echo "[ERROR] All of -h (Tracing DB host), -p (Tracing DB port), -a (Tracing DB admin name), -m (Tracing DB admin password), -u (user for the tracing app), -d (the name of the database used for tracing), and -s (password of the user for the tracing app) are required" >&2
  exit 1
fi

DEFAULT_DB=defaultdb
script_dir=$(cd "$(dirname "$0")" && pwd)
SQL_SCRIPT="${script_dir}/v2.sql"

# PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN  -d $DB_NAME -c '\dt'
# echo $?
echo "Attempting connection to DB $DB_NAME"
DB_EXEC="$(PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DB_NAME -c '\dt' 2>&1)"
DB_EXEC_CODE=$?
# echo $DB_EXEC $DB_EXEC_CODE


if [ $DB_EXEC_CODE -ne 0 ]; then

    if echo "$DB_EXEC" | grep -q "selected db doesn't exist"; then
        echo "DB $DB_NAME not found... creating..."
        PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DEFAULT_DB -c "CREATE DATABASE $DB_NAME;"
    else

        echo "[ERROR] An error has occured when trying to connect to DB $DB_NAME (wasn't able to check its existance): $DB_EXEC"
        exit $DB_EXEC_CODE
    fi
fi

echo "Attempting connection to DB $DB_NAME"


echo -n "\nCreate table(s) from script $SQL_SCRIPT\n"
PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DB_NAME -f $SQL_SCRIPT

echo -n "\nCreate app user\n"
PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DB_NAME -c "CREATE USER $USER WITH PASSWORD '$USER_PASSWORD' READWRITE;"
echo -n "\nRevoke ADMIN for user '${USER}' on db '${DB_NAME}'\n"
PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DB_NAME -c "REVOKE ADMIN TO USER $USER;"
echo -n "\nRevoke SELECT, INSERT, CREATE, UPDATE, DELETE, DROP, ALTER for user '${USER}' on db '${DEFAULT_DB}'\n"
PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DEFAULT_DB -c "REVOKE SELECT, INSERT, CREATE, UPDATE, DELETE, DROP, ALTER ON DATABASE $DEFAULT_DB TO USER $USER;"
echo -n "\nRevoke CREATE, UPDATE, DELETE, DROP, ALTER for user '${USER}' on db '${DB_NAME}'\n"
PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DB_NAME -c "REVOKE CREATE, UPDATE, DELETE, DROP, ALTER ON DATABASE $DB_NAME TO USER $USER;"
echo -n "\nGrant SELECT, INSERT to user '${USER}' on db '${DB_NAME}'\n"
PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DB_NAME -c "GRANT SELECT, INSERT ON DATABASE $DB_NAME TO USER $USER;"

echo -n "\nCheck user '${USER}' permissions on db '${DB_NAME}'\n"
DB_EXEC="$(PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DB_NAME -c "SHOW GRANTS FOR $USER;" 2>&1)"
echo $DB_EXEC
found=""
ops="CREATE UPDATE DELETE DROP ALTER"
for e in $ops; do
    case "$DB_EXEC" in
        *"$e"*) found="$e"; break ;;
    esac
done

if [ -n "$found" ]; then
    echo "[ERROR] On db '${DEFAULT_DB}', user '${USER}' should not have the following permissions: $found. Exiting..."
    exit 2
fi

echo -n "\nShow user '${USER}' permissions on db '${DEFAULT_DB}'\n"
DB_EXEC="$(PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DEFAULT_DB -c "SHOW GRANTS FOR $USER;" 2>&1)"
echo $DB_EXEC
found=""
ops="SELECT INSERT CREATE UPDATE DELETE DROP ALTER"
for e in $ops; do
    case "$DB_EXEC" in
        *"$e"*) found="$e"; break ;;
    esac
done

if [ -n "$found" ]; then
    echo "[ERROR] On db '${DEFAULT_DB}', user '${USER}' should not have the following permissions: $found. Exiting..."
    exit 2
fi

# PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DB_NAME -c "SHOW GRANTS;"
# PGPASSWORD="$USER_PASSWORD" psql -h $HOST -p $PORT -U $USER -d $DB_NAME -c "SHOW GRANTS;"

DB_EXEC="$(PGPASSWORD="$USER_PASSWORD" psql -h $HOST -p $PORT -U $USER -d $DEFAULT_DB -c "SHOW GRANTS FOR $USER;" 2>&1)"
DB_EXEC_CODE=$?
if [ $DB_EXEC_CODE -eq 0 ]; then
    echo "[ERROR] User $USER still has access to DB $DEFAULT_DB"
    exit 1
fi

# DB_EXEC="$(PGPASSWORD="$ADMIN_PASSWORD" psql -h $HOST -p $PORT -U $ADMIN -d $DB_NAME -c "SHOW GRANTS FOR $USER;" 2>&1)"
# echo $DB_EXEC






