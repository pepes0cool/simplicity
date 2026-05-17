import os
import json
import csv
import psycopg2
from psycopg2.extras import execute_values
import sys
from dotenv import load_dotenv
import meilisearch
import ast

if os.path.exists("app.env"):
    load_dotenv(dotenv_path="app.env")

PG_CONFIG = {
    "dbname": os.getenv("DB_NAME"),
    "user": os.getenv("DB_USER"),
    "password": os.getenv("DB_PASSWORD"),
    "host": os.getenv("DB_HOST", "postgres"), # Default to 'postgres' service name
    "port": os.getenv("DB_PORT", "5432"),
}

print(f"Connecting to DB at {PG_CONFIG['host']}:{PG_CONFIG['port']} (DB: {PG_CONFIG['dbname']})")

MEILI_HOST = os.getenv("MEILI_HOST")
MEILI_KEY = os.getenv("MEILI_MASTER_KEY")
CSV_FILE_PATH = 'MM-Food-100K_r2.csv'

try:
    meili = meilisearch.Client(MEILI_HOST, MEILI_KEY)
    index = meili.index('foods')
    index.update_searchable_attributes(['name', 'ingredients', 'category', 'description'])
    index.update_filterable_attributes(['category', 'calories', 'id', 'protein_g', 'carbs_g', 'fat_g'])

    ex_idx = meili.index('exercises')
    ex_idx.update_searchable_attributes(['name', 'primaryMuscles', 'secondaryMuscles', 'category', 'equipment'])
    ex_idx.update_filterable_attributes(['level', 'category', 'equipment', 'force', 'mechanic', 'id'])
    print(f"Meilisearch connected at {MEILI_HOST}")
except Exception as e:
    print(f"Meilisearch connection warning: {e}")
    meili = None

CATEGORY_MAP = {
    "Homemade food": "HOMEMADE",
    "Restaurant food": "RESTAURANT",
    "Package food": "PACKAGED",
    "Street food": "STREET_FOOD"
}
EXERCISES_BASE_DIR = 'static/exercises'
IMAGE_BASE_URL = os.getenv("R2_PUBLIC_DOMAIN")
def seed_exercises():
    """Connects to the database and seeds exercise data by matching JSON files to their corresponding asset folders."""
    conn = None
    inserted_count = 0
    updated_count = 0
    skipped_count = 0

    meili_exercises_batch = []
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
        conn = psycopg2.connect(**PG_CONFIG)
        cur = conn.cursor()
        print("Connection successful.")

        # Check if already seeded
        cur.execute("SELECT COUNT(*) FROM exercises;")
        count = cur.fetchone()[0]
        if count > 0:
            print(f"✅ Database already contains {count} exercises. Skipping seeding.")
            return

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
                                                           RETURNING xmin; -- xmin is 0 for updates, non-zero for inserts   \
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

                images_list = []
                sql_images = "INSERT INTO exercise_images (exercise_id, image_url, position_no) VALUES (%s, %s, %s);"
                for i, image_filename in enumerate(data.get('images', [])):
                    full_url = f"{IMAGE_BASE_URL}/{EXERCISES_BASE_DIR}/{image_filename}"
                    images_list.append(full_url)
                    cur.execute(sql_images, (exercise_id, full_url, i))

                meili_doc = {
                    "id": data['id'],
                    "name": data['name'],
                    "force": data.get('force'),
                    "level": data.get('level'),
                    "mechanic": data.get('mechanic'),
                    "equipment": data.get('equipment'),
                    "category": data.get('category'),
                    "primaryMuscles": data.get('primaryMuscles', []),
                    "secondaryMuscles": data.get('secondaryMuscles', []),
                    "instructions": data.get('instructions', []),
                    "image_url": images_list[0] if images_list else None,
                    "images": images_list
                }
                meili_exercises_batch.append(meili_doc)

                conn.commit()

            except Exception as e:
                print(f"ERROR processing '{data.get('name', 'N/A')}': {e}")
                conn.rollback()
                skipped_count += 1
        if meili and meili_exercises_batch:
            print(f"🚀 Indexing {len(meili_exercises_batch)} exercises in Meilisearch...")
            try:
                task = meili.index('exercises').add_documents(meili_exercises_batch)
                print(f"✅ Exercises sent to Meilisearch (Task UID: {task.task_uid})")
            except Exception as e:
                print(f"❌ Failed to index exercises: {e}")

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

def parse_json_field(field_value):
    """
    Safely parses fields that look like JSON strings (e.g., ingredients, portion_size).
    Handles cases where the CSV might use single quotes instead of double quotes.
    """
    if not field_value:
        return []

    try:
        # Try standard JSON
        return json.loads(field_value)
    except json.JSONDecodeError:
        try:
            # Fallback for Python-style string representation (single quotes)
            return ast.literal_eval(field_value)
        except:
            return []

def seed_foods():
    conn = None
    try:
        print(f"📂 Opening CSV file: '{CSV_FILE_PATH}'...")

        if not os.path.exists(CSV_FILE_PATH):
            print(f"❌ ERROR: File not found. Exiting.", file=sys.stderr)
            return

        print("🔌 Connecting to the database...")
        conn = psycopg2.connect(**PG_CONFIG)
        cur = conn.cursor()
        print("✅ Connection successful.")

        # Check if already seeded
        cur.execute("SELECT COUNT(*) FROM foods;")
        count = cur.fetchone()[0]
        if count > 0:
            print(f"✅ Database already contains {count} foods. Skipping seeding.")
            return

        batch_size = 1000
        sql_batch = []   # For Postgres
        meili_batch = [] # For Meilisearch
        total_inserted = 0

        insert_query = """
                       INSERT INTO foods (
                           name, image_url, category, ingredients, portion_description,
                           calories, protein_g, fat_g, carbs_g, cooking_method, food_prob
                       ) VALUES %s RETURNING id
                       """

        with open(CSV_FILE_PATH, 'r', encoding='utf-8') as f:
            reader = csv.DictReader(f)
            print("Starting data processing...")

            for i, row in enumerate(reader):
                # --- 1. PREPARE DATA ---
                name = row.get('dish_name', 'Unknown')
                image_url = row.get('image_url', '')
                cooking_method = row.get('cooking_method', '')
                food_prob = float(row.get('food_prob', 0)) if row.get('food_prob') else 0.0

                raw_cat = row.get('food_type', '')
                category = CATEGORY_MAP.get(raw_cat, 'UNKNOWN')

                ingredients = parse_json_field(row.get('ingredients', '[]'))
                portion_desc = parse_json_field(row.get('portion_size', '[]'))
                nutrition_data = parse_json_field(row.get('nutritional_profile', '{}'))

                calories = float(nutrition_data.get('calories_kcal', nutrition_data.get('calories', 0)))
                protein = float(nutrition_data.get('protein_g', 0))
                fat = float(nutrition_data.get('fat_g', 0))
                carbs = float(nutrition_data.get('carbohydrate_g', nutrition_data.get('carbs_g', 0)))

                record = (
                    name, image_url, category, ingredients, portion_desc,
                    calories, protein, fat, carbs, cooking_method, food_prob
                )
                sql_batch.append(record)

                if len(sql_batch) >= batch_size:
                    ids = execute_values(cur, insert_query, sql_batch, fetch=True)
                    if meili:
                        current_meili_batch = []
                        for db_id_tuple, original_data in zip(ids, sql_batch):

                            doc = {
                                "id": db_id_tuple[0],
                                "name": original_data[0],
                                "image_url": original_data[1],
                                "category": original_data[2],
                                "ingredients": original_data[3],
                                "calories": original_data[5],
                                "protein_g": original_data[6],
                                "fat_g": original_data[7],
                                "carbs_g": original_data[8]
                            }
                            current_meili_batch.append(doc)

                        meili.index('foods').add_documents(current_meili_batch)

                    conn.commit()
                    total_inserted += len(sql_batch)
                    print(f"   Processed {total_inserted} rows...", end='\r')

                    sql_batch = []
            if sql_batch:
                ids = execute_values(cur, insert_query, sql_batch, fetch=True)
                if meili:
                    current_meili_batch = []
                    for db_id_tuple, original_data in zip(ids, sql_batch):
                        doc = {
                            "id": db_id_tuple[0],
                            "name": original_data[0],
                            "image_url": original_data[1],
                            "category": original_data[2],
                            "ingredients": original_data[3],
                            "calories": original_data[5],
                            "protein_g": original_data[6],
                            "fat_g": original_data[7],
                            "carbs_g": original_data[8]
                        }
                        current_meili_batch.append(doc)
                    meili.index('foods').add_documents(current_meili_batch)

                conn.commit()
                total_inserted += len(sql_batch)
        print(f"\n\n🎉 Success! Total foods seeded: {total_inserted}")

    except psycopg2.Error as e:
        print(f"\nDATABASE ERROR: {e}", file=sys.stderr)
        if conn: conn.rollback()
    except Exception as e:
        print(f"\nUNEXPECTED ERROR: {e}", file=sys.stderr)
    finally:
        if conn: conn.close()

def seed_dev_data():
    """Connects to the database and runs the SQL commands from dev_seed.sql."""
    conn = None
    try:
        # Find dev_seed.sql path
        candidates = [
            "db/seed/dev_seed.sql",
            "/app/db/seed/dev_seed.sql"
        ]
        sql_path = None
        for candidate in candidates:
            if os.path.exists(candidate):
                sql_path = candidate
                break
        
        if not sql_path:
            print("⚠️ Warning: dev_seed.sql not found in candidates. Skipping dev data seeding.")
            return

        print(f"📖 Reading SQL seed script from '{sql_path}'...")
        with open(sql_path, "r", encoding="utf-8") as f:
            sql_script = f.read()

        print("🔌 Connecting to the database to seed dev data...")
        conn = psycopg2.connect(**PG_CONFIG)
        cur = conn.cursor()
        
        # Psycopg2 parses '%' as a format placeholder. Since this static script uses literal '%'
        # (for modulo operations or LIKE wildcards) and no actual placeholders, we double all '%' characters
        # to '%%' to prevent psycopg2 from attempting format interpolation.
        escaped_script = sql_script.replace('%', '%%')
        
        cur.execute(escaped_script)
        conn.commit()
        print("✅ Dev seed data executed successfully.")

    except psycopg2.Error as e:
        print(f"❌ DATABASE ERROR during dev seeding: {e}", file=sys.stderr)
        if conn:
            conn.rollback()
    except Exception as e:
        print(f"❌ UNEXPECTED ERROR during dev seeding: {e}", file=sys.stderr)
    finally:
        if conn:
            conn.close()

if __name__ == "__main__":
    seed_exercises()
    seed_foods()
    seed_dev_data()