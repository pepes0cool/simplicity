import os
import json
import csv
import psycopg2
from psycopg2.extras import execute_values
import sys
from dotenv import load_dotenv
import ast

load_dotenv(dotenv_path="app.env")

DB_CONFIG = {
    "dbname": os.getenv("DB_NAME"),
    "user": os.getenv("DB_USER"),
    "password": os.getenv("DB_PASSWORD"),
    "host": os.getenv("DB_HOST"),
    "port": os.getenv("DB_PORT")
}

CSV_FILE_PATH = 'MM-Food-100K.csv'

CATEGORY_MAP = {
    "Homemade food": "HOMEMADE",
    "Restaurant food": "RESTAURANT",
    "Package food": "PACKAGED",
    "Street food": "STREET_FOOD"
}
EXERCISES_BASE_DIR = 'static/exercises'
def seed_exercises():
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
                                                           RETURNING xmin; -- xmin is 0 for updates, non-zero for inserts  \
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
            print(f"❌ ERROR: File not found at '{CSV_FILE_PATH}'. Exiting.", file=sys.stderr)
            return

        # Connect to DB
        print("🔌 Connecting to the database...")
        conn = psycopg2.connect(**DB_CONFIG)
        cur = conn.cursor()
        print("✅ Connection successful.")

        # Batching variables
        batch_size = 1000
        batch_data = []
        total_inserted = 0

        # The SQL Query
        insert_query = """
                       INSERT INTO foods (
                           name,
                           image_url,
                           category,
                           ingredients,
                           portion_description,
                           calories,
                           protein_g,
                           fat_g,
                           carbs_g,
                           cooking_method,
                           food_prob
                       ) VALUES %s \
                       """

        with open(CSV_FILE_PATH, 'r', encoding='utf-8') as f:
            # Using DictReader to map columns automatically by header name
            reader = csv.DictReader(f)

            print("🔄 Starting data processing...")

            for i, row in enumerate(reader):

                # 1. Basic Fields
                name = row.get('dish_name', 'Unknown')
                image_url = row.get('image_url', '')
                cooking_method = row.get('cooking_method', '')
                food_prob = float(row.get('food_prob', 0)) if row.get('food_prob') else 0.0

                # 2. Category Mapping
                raw_cat = row.get('food_type', '')
                category = CATEGORY_MAP.get(raw_cat, 'UNKNOWN')

                # 3. Array Fields (Ingredients & Portion)
                # The image shows these are lists inside strings: "['chicken', 'salt']"
                ingredients = parse_json_field(row.get('ingredients', '[]'))
                portion_desc = parse_json_field(row.get('portion_size', '[]'))

                # 4. Nutrition Profile
                # The image shows this is a JSON object: {"fat_g": 25, "energy": 300...}
                nutrition_data = parse_json_field(row.get('nutritional_profile', '{}'))

                # Extract macros safely (default to 0 if key missing)
                # Note: Adjust keys ('energy', 'carbohydrate') based on exact JSON content if different
                calories = float(nutrition_data.get('calories_kcal', nutrition_data.get('calories', 0)))
                protein = float(nutrition_data.get('protein', nutrition_data.get('protein_g', 0)))
                fat = float(nutrition_data.get('fat_g', nutrition_data.get('fat_g', 0)))
                carbs = float(nutrition_data.get('carbohydrate_g', nutrition_data.get('carbs_g', 0)))

                # 5. Add to batch
                record = (
                    name,
                    image_url,
                    category,
                    ingredients,      # Python List maps to Postgres Array
                    portion_desc,     # Python List maps to Postgres Array
                    calories,
                    protein,
                    fat,
                    carbs,
                    cooking_method,
                    food_prob
                )
                batch_data.append(record)

                # 6. Execute Batch
                if len(batch_data) >= batch_size:
                    execute_values(cur, insert_query, batch_data)
                    conn.commit()
                    total_inserted += len(batch_data)
                    print(f"   Processed {total_inserted} rows...", end='\r')
                    batch_data = []

            # Insert remaining rows
            if batch_data:
                execute_values(cur, insert_query, batch_data)
                conn.commit()
                total_inserted += len(batch_data)

        print(f"\n\n🎉 Success! Total foods seeded: {total_inserted}")

    except psycopg2.Error as e:
        print(f"\n❌ DATABASE ERROR: {e}", file=sys.stderr)
        if conn:
            conn.rollback()
    except Exception as e:
        print(f"\n❌ UNEXPECTED ERROR: {e}", file=sys.stderr)
    finally:
        if conn:
            conn.close()
            print("Database connection closed.")

if __name__ == "__main__":
    seed_exercises()
    seed_foods()