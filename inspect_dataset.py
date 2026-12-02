
import json

# Load questions
questions = {}

with open("data/raw/questions.jsonl", "r", encoding="utf-8") as file:
    for line in file:
        record = json.loads(line)
        questions[record["id"]] = record

# Load mappings
with open("data/raw/haystacks/lme_v2_small.json", "r", encoding="utf-8") as file:
    mappings = json.load(file)

# Select first Web question
web_question_id = next(
    question_id
    for question_id, question in questions.items()
    if question["domain"] == "web"
)

# Select its first mapped trajectory
trajectory_id = mappings[web_question_id][0]

print("\n========== COMPLETE TRAJECTORY ==========")
print("Question:", questions[web_question_id]["question"])
print("Trajectory ID:", trajectory_id)

# Find and inspect trajectory
with open("data/raw/trajectories.jsonl", "r", encoding="utf-8") as file:
    for line in file:
        record = json.loads(line)

        if record["id"] == trajectory_id:

            print("\nOutcome:", record.get("outcome"))
            print("Total states:", len(record.get("states", [])))

            for state in record.get("states", []):
                print("\n--- STATE", state.get("state_index"), "---")
                print("Step:", state.get("step"))
                print("Action:", state.get("action"))
                print("URL:", state.get("url"))

            break

print("\n========== COMPLETE ==========")
