from roboflow import Roboflow

rf = Roboflow(api_key="omuwpGMivUJyps9lcWso")

# Search for available datasets
search_terms = ["yoga pose", "pushup", "squat", "deadlift", "plank"]

for term in search_terms:
    print(f"\nSearching for: {term}")
    try:
        results = rf.search(term, type="dataset")
        for r in results[:3]:
            print(f"  - {r.get('slug')} | workspace: {r.get('workspace')}")
    except Exception as e:
        print(f"  Error: {e}")
