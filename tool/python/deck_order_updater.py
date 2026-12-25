import argparse
import json
import os
from pathlib import Path
import subprocess


def rename_image_files(files_folder) -> dict:
    deck_dict = dict()

    for filename in os.listdir(files_folder):
        print(f"File {filename}")
        file_name, file_extension = os.path.splitext(filename)

        # Приводим number2 к формату "00" если значение меньше 10
        current_value = extract_number(file_name, 0)
        new_value = extract_number(file_name, 1)
        deck_dict[current_value] = new_value

        new_filename = f"{new_value}{file_extension}"

        current_path = os.path.join(files_folder, filename)
        new_path = os.path.join(files_folder, new_filename)

        os.rename(current_path, new_path)
        print(f"File {filename} renamed to {new_filename}")

    return deck_dict


def extract_number(file_name, index) -> str:
    parts = file_name.split("_")
    number = int(parts[index]) - 1
    return f"{number:02}"


def change_number_in_json(block_name, file_paths, value_dict) -> dict:
    id_dict = dict()

    for file_path in file_paths:
        with open(file_path, "r+", encoding="utf-8") as file:
            json_data = json.load(file)
            object_block = json_data["Object"]

            if block_name not in object_block:
                continue

            old_json_value = object_block[block_name]
            old_card_number = str(old_json_value)[-2:]
            new_card_number = value_dict.get(old_card_number, None)
            if new_card_number == None:
                continue

            new_json_value = int(str(old_json_value)[:-2] + new_card_number)
            object_block[block_name] = new_json_value

            id_dict[old_json_value] = new_json_value

            json_data["Object"] = object_block
            file.seek(0)
            json.dump(json_data, file, indent=4)
            file.truncate()

            print(f"change_number_in_json - {old_json_value} -> {new_json_value}")

    return id_dict


def find_and_replace_old_values(block_name, file_paths, value_dict):
    # Apply permutations simultaneously so a swap cannot remap an ID twice.
    for file_path in file_paths:
        data = json.loads(file_path.read_text(encoding="utf-8"))
        ids = data["Object"].get(block_name, [])
        updated = [value_dict.get(card, card) for card in ids]
        if updated != ids:
            data["Object"][block_name] = updated
            file_path.write_text(json.dumps(data, indent=4), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", choices=["en", "ru"], required=True)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--images", default="../images")
    args = parser.parse_args()
    targets = json.loads(subprocess.check_output(
        ["node", "-r", "ts-node/register", "tool/deckTargets.ts", args.lang],
        encoding="utf-8"))
    print(targets["url"], len(targets["files"]), "objects")
    if args.dry_run:
        return
    files = [Path("mod/src") / name for name in targets["files"]]
    bindings = Path("mod/locales/bindings.json")
    rows = json.loads(bindings.read_text(encoding="utf-8"))
    order = rename_image_files(args.images)
    changed = change_number_in_json("CardID", files, order)
    find_and_replace_old_values("DeckIDs", files, changed)
    for row in rows:
        if row[0] == "atlas.shadowStrategy" and len(row) == 4:
            row[3] = changed.get(row[3], row[3])
    bindings.write_text("[\n" + ",\n".join("    " + json.dumps(row) for row in rows) + "\n]\n",
                        encoding="utf-8")


if __name__ == "__main__":
    main()
