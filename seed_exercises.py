import os
import json
import psycopg2
import sys
from dotenv import load_dotenv


load_dotenv(dotenv_path="app.env")

DB_CONFIG = {
    "dbname": os.getenv("DB_NAME"),
    "user": os.getenv("DB_USER"),
    "password": os.getenv("DB_PASSWORD"),
    "host": os.getenv("DB_HOST"),
    "port": os.getenv("DB_PORT")
}

# --- PATH CONFIGURATION ---
# The path to the main folder containing all exercise assets.
EXERCISES_BASE_DIR = './exercises'

def seed_database():
    """Connects to the database and seeds exercise data by matching JSON files to their corresponding asset folders."""
    conn = None
    inserted_count = 0
    updated_count = 0
    skipped_count = 0

    try:
        print(f"Scanning directory: '{EXERCISES_BASE_DIR}'...")
        all_json_files = []
        all_image_dirs = {}

        if not os.path.exists(EXERCISES_BASE_DIR):
            print(f" ERROR: Base directory not found at '{EXERCISES_BASE_DIR}'. Exiting.", file=sys.stderr)
            return

        for item_name in os.listdir(EXERCISES_BASE_DIR):
            full_path = os.path.join(EXERCISES_BASE_DIR, item_name)
            if os.path.isdir(full_path):
                all_image_dirs[item_name] = full_path
            elif item_name.endswith('.json'):
                all_json_files.append(full_path)

        print(f"Found {len(all_json_files)} JSON files and {len(all_image_dirs)} directories.")

        print("\nConnecting to the database...")
        conn = psycopg2.connect(**DB_CONFIG)
        cur = conn.cursor()
        print("Connection successful.")

        for json_path in all_json_files:
            base_name = os.path.splitext(os.path.basename(json_path))[0]

            if base_name not in all_image_dirs:
                print(f" Warning: Found JSON '{json_path}' but no matching directory. Skipping.")
                skipped_count += 1
                continue

            try:
                with open(json_path, 'r', encoding='utf-8') as f:
                    data = json.load(f)


                sql_exercise = """
                               INSERT INTO exercises (id, name, force, level, mechanic, equipment, category)
                               VALUES (%s, %s, %s, %s, %s, %s, %s)
                                   ON CONFLICT (id) DO UPDATE SET
                                   name = EXCLUDED.name, force = EXCLUDED.force, level = EXCLUDED.level,
                                                           mechanic = EXCLUDED.mechanic, equipment = EXCLUDED.equipment,
                                                           category = EXCLUDED.category, updated_at = NOW()
                                                           RETURNING xmin; -- xmin is 0 for updates, non-zero for inserts \
                               """
                cur.execute(sql_exercise, (
                    data['id'], data['name'], data.get('force'),
                    data.get('level').upper() if data.get('level') else None,
                    data.get('mechanic'), data.get('equipment'), data.get('category')
                ))

                is_insert = cur.fetchone()[0] != 0
                if is_insert:
                    inserted_count += 1
                else:
                    updated_count += 1

                exercise_id = data['id']
                cur.execute("DELETE FROM exercise_muscles WHERE exercise_id = %s;", (exercise_id,))
                cur.execute("DELETE FROM exercise_instructions WHERE exercise_id = %s;", (exercise_id,))
                cur.execute("DELETE FROM exercise_images WHERE exercise_id = %s;", (exercise_id,))

                sql_muscles = "INSERT INTO exercise_muscles (exercise_id, role, muscle_name) VALUES (%s, %s, %s);"
                for muscle in data.get('primaryMuscles', []):
                    cur.execute(sql_muscles, (exercise_id, 'primary', muscle))
                for muscle in data.get('secondaryMuscles', []):
                    cur.execute(sql_muscles, (exercise_id, 'secondary', muscle))

                sql_instructions = "INSERT INTO exercise_instructions (exercise_id, step_no, text) VALUES (%s, %s, %s);"
                for i, instruction in enumerate(data.get('instructions', [])):
                    cur.execute(sql_instructions, (exercise_id, i + 1, instruction))

                sql_images = "INSERT INTO exercise_images (exercise_id, image_url, position_no) VALUES (%s, %s, %s);"
                for i, image_filename in enumerate(data.get('images', [])):
                    full_relative_path = os.path.join(image_filename,'').replace('\\', '/')
                    cur.execute(sql_images, (exercise_id, full_relative_path, i))

                conn.commit()

            except Exception as e:
                print(f"ERROR processing '{data.get('name', 'N/A')}': {e}")
                conn.rollback()
                skipped_count += 1

    except psycopg2.OperationalError as e:
        print(f"DATABASE CONNECTION ERROR: {e}", file=sys.stderr)
    except Exception as e:
        print(f"An unexpected error occurred: {e}", file=sys.stderr)
    finally:
        if conn is not None:
            conn.close()
            print("\nDatabase connection closed.")

        print("\n--- Seeding Summary ---")
        print(f"New exercises inserted: {inserted_count}")
        print(f"Existing exercises updated: {updated_count}")
        print(f"Items skipped due to errors or no match: {skipped_count}")
        print("-----------------------")

if __name__ == "__main__":
    seed_database()

