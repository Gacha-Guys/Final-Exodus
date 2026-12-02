# Local battle turn calculator

Run the main FastAPI server from `backend/`. In a second terminal at the repository root, start the calculator with the same backend virtual environment:

```sh
backend/.venv/bin/python frontend/python/local.py
```

On Windows use `backend\.venv\Scripts\python.exe frontend\python\local.py`. Keep both processes running while playing. Godot calls the calculator at `127.0.0.1:22567/calculate` after the party chooses its moves. The main API initializes the stage and processes the submitted turn. Entering a stage through Story sets the stage ID. A playable battle also needs stage data and three party members in the main API's database.
