
import json
import getpass
from pathlib import Path

import mysql.connector


# --------------------------------------------------
# 1. FILE LOCATIONS
# --------------------------------------------------

BASE_DIR = Path(__file__).resolve().parent

QUESTIONS_FILE = BASE_DIR / "data" / "raw" / "questions.jsonl"
TRAJECTORIES_FILE = BASE_DIR / "data" / "raw" / "trajectories.jsonl"


# --------------------------------------------------
# 2. DATABASE CONNECTION
# --------------------------------------------------

def connect_database():
    password = getpass.getpass("Enter your MySQL root password: ")

    return mysql.connector.connect(
        host="localhost",
        user="root",
        password=password,
        database="agent_performance_db",
        charset="utf8mb4",
        use_unicode=True
    )


# --------------------------------------------------
# 3. CONVERT VALUES SAFELY
# --------------------------------------------------

def to_text(value):
    if value is None:
        return None

    if isinstance(value, str):
        return value

    return json.dumps(value, ensure_ascii=False)


# --------------------------------------------------
# 4. IMPORT QUESTIONS
# --------------------------------------------------

def import_questions(cursor, connection):

    print("\nImporting benchmark questions...")

    query = """
        INSERT INTO questions (
            question_id,
            domain,
            environment,
            question_type,
            question_text,
            image,
            answer,
            eval_function
        )
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
    """

    batch = []
    total = 0

    with open(QUESTIONS_FILE, "r", encoding="utf-8") as file:

        for line in file:
            if not line.strip():
                continue

            record = json.loads(line)

            batch.append((
                str(record["id"]),
                record.get("domain"),
                record.get("environment"),
                record.get("question_type"),
                to_text(record.get("question")) or "",
                to_text(record.get("image")),
                to_text(record.get("answer")) or "",
                to_text(record.get("eval_function"))
            ))

            if len(batch) >= 100:
                cursor.executemany(query, batch)
                total += len(batch)
                batch.clear()

    if batch:
        cursor.executemany(query, batch)
        total += len(batch)

    connection.commit()

    print(f"Questions imported: {total}")


# --------------------------------------------------
# 5. IMPORT TRAJECTORIES AND THEIR STATES
# --------------------------------------------------

def import_trajectories(cursor, connection):

    print("\nImporting agent trajectories and execution states...")
    print("This may take some time because the dataset is large.")

    trajectory_query = """
        INSERT INTO trajectories (
            trajectory_id,
            domain,
            environment,
            outcome,
            total_states
        )
        VALUES (%s, %s, %s, %s, %s)
    """

    state_query = """
        INSERT INTO trajectory_states (
            trajectory_id,
            state_index,
            step_number,
            page_url,
            action_details,
            agent_thought,
            accessibility_tree
        )
        VALUES (%s, %s, %s, %s, %s, %s, %s)
    """

    total_trajectories = 0
    total_states = 0

    with open(TRAJECTORIES_FILE, "r", encoding="utf-8") as file:

        for line in file:

            if not line.strip():
                continue

            record = json.loads(line)

            trajectory_id = str(record["id"])
            states = record.get("states") or []

            cursor.execute(
                trajectory_query,
                (
                    trajectory_id,
                    record.get("domain"),
                    record.get("environment"),
                    record.get("outcome"),
                    len(states)
                )
            )

            state_batch = []

            for index, state in enumerate(states):

                state_batch.append((
                    trajectory_id,
                    state.get("state_index", index),
                    state.get("step"),
                    state.get("url"),
                    to_text(state.get("action")),
                    to_text(state.get("thought")),
                    to_text(state.get("accessibility_tree"))
                ))

            if state_batch:
                cursor.executemany(state_query, state_batch)
                total_states += len(state_batch)

            total_trajectories += 1

            # Commit regularly to manage the large dataset.
            if total_trajectories % 20 == 0:
                connection.commit()
                print(
                    f"Trajectories: {total_trajectories} | "
                    f"States: {total_states}"
                )

    connection.commit()

    print(f"\nTotal trajectories imported: {total_trajectories}")
    print(f"Total execution states imported: {total_states}")


# --------------------------------------------------
# 6. MAIN IMPORT PROCESS
# --------------------------------------------------

def main():

    if not QUESTIONS_FILE.exists():
        print(f"Questions file not found: {QUESTIONS_FILE}")
        return

    if not TRAJECTORIES_FILE.exists():
        print(f"Trajectories file not found: {TRAJECTORIES_FILE}")
        return

    connection = None
    cursor = None

    try:
        print("Connecting to MySQL...")

        connection = connect_database()
        cursor = connection.cursor()

        print("MySQL connection successful.")

        # Clear previous imported data.
        # This affects only these three project tables.
        print("\nPreparing tables for a fresh import...")

        cursor.execute("DELETE FROM trajectory_states")
        cursor.execute("DELETE FROM trajectories")
        cursor.execute("DELETE FROM questions")

        connection.commit()

        import_questions(cursor, connection)

        import_trajectories(cursor, connection)

        print("\n===================================")
        print("DATASET IMPORT COMPLETED SUCCESSFULLY")
        print("===================================")

    except Exception as error:

        if connection and connection.is_connected():
            connection.rollback()

        print("\nIMPORT FAILED")
        print("Error:", error)

    finally:

        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()

        print("\nDatabase connection closed.")


if __name__ == "__main__":
    main()
