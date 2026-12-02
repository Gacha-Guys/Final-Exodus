import random

MAX_ITEM_ID = 23

RATES = [(95, "item"), (100, "character")] # 95% chance for an item


def pick_new_character(valid, owned): # random valid character that the user doesn't own
    available = []
    for character_id in valid:
        if character_id not in owned:
            available.append(character_id)

    if len(available) == 0:
        return None
    return random.choice(available)


# valid_characters: ids of characters with is_enemy = 0 (the route gets these from the database)
def roll(count, valid_characters, owned_characters): # Return a list of lists, formatted [id, type]
    owned = set(owned_characters)
    results = []

    for pull_number in range(count):
        rolled = random.randint(1, 100)

        rolled_type = None
        for entry in RATES:
            if rolled <= entry[0]:
                rolled_type = entry[1]
                break

        if rolled_type == "character":
            choice = pick_new_character(valid_characters, owned)
            if choice is None:
                rolled_type = "item"
            else:
                owned.add(choice)

        if rolled_type != "character": #can't do else because of how duplicate checking works
            rolled_type = "item"
            choice = random.randint(1, MAX_ITEM_ID)

        results.append([choice, rolled_type])

    return results


if __name__ == "__main__":  # Testing
    for result in roll(12, [1, 2, 3, 4, 5], []):
        print(result)