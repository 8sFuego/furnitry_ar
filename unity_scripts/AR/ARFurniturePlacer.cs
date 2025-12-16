using UnityEngine;
using UnityEngine.XR.ARFoundation;
using UnityEngine.XR.ARSubsystems;
using System.Collections.Generic;
using UnityEngine.EventSystems;


public class ARFurniturePlacer : MonoBehaviour
{
    [Header("Main model from ViewerScene")]
    private GameObject mainModel;       // The prefab
    private GameObject mainInstance;    // Only one instance
    private bool mainPlaced = false;

    [Header("Extra furniture selection")]
    public FurnitureCatalog catalog;

    // -1 = main, 0+ = catalog prefabs
    public int selectedIndex = -1;

    // Store ONE instance per type
    private Dictionary<int, GameObject> spawnedFurniture = new Dictionary<int, GameObject>();

    private ARRaycastManager raycastManager;
    private static List<ARRaycastHit> hits = new List<ARRaycastHit>();

    private bool uiTouchBlocked = false;

    [Header("Obstacle Detection")]
    public Material obstacleRedMaterial;

    void Start()
    {
        raycastManager = FindObjectOfType<ARRaycastManager>();

        // Load main model from viewer
        if (SelectedModelHolder.Instance != null)
            mainModel = SelectedModelHolder.Instance.modelPrefab;

        if (mainModel != null)
        {
            mainInstance = Instantiate(mainModel);
            mainInstance.SetActive(false);

            // ADD OBSTACLE DETECTION
            ObstacleDetection od = mainInstance.AddComponent<ObstacleDetection>();
            od.obstacleMaterial = obstacleRedMaterial;
        }

        Debug.Log("Main AR model loaded OK: " + mainModel?.name);
    }

    void Update()
    {
#if UNITY_EDITOR
        HandleEditorRaycast();
#else
        HandleTouchRaycast();
#endif
    }

    // -------------------------------
    // Mobile tap placement
    // -------------------------------
    void HandleTouchRaycast()
    {
        if (Input.touchCount == 0)
        {
            uiTouchBlocked = false;
            return;
        }

        Touch t = Input.GetTouch(0);

        // TOUCH BEGAN — detect if UI was hit
        if (t.phase == TouchPhase.Began)
        {
            if (EventSystem.current.IsPointerOverGameObject(t.fingerId))
            {
                uiTouchBlocked = true;  // block entire touch
                return;
            }
            else
            {
                uiTouchBlocked = false;
            }
        }

        // If UI was touched earlier, ignore entire gesture
        if (uiTouchBlocked)
            return;

        // Only AR floor taps reach this
        if (t.phase != TouchPhase.Began)
            return;

        if (raycastManager.Raycast(t.position, hits, TrackableType.PlaneWithinPolygon))
        {
            Pose pose = hits[0].pose;
            PlaceObject(pose);
        }
    }

    // -------------------------------
    // Editor click placement
    // -------------------------------
    void HandleEditorRaycast()
    {
        if (!Input.GetMouseButtonDown(0)) return;

        Ray ray = Camera.main.ScreenPointToRay(Input.mousePosition);

        if (Physics.Raycast(ray, out RaycastHit hit))
        {
            Pose pose = new Pose(hit.point, Quaternion.identity);
            PlaceObject(pose);
        }
    }

    // -------------------------------
    // FIXED: Only 1 per type
    // -------------------------------
    void PlaceObject(Pose pose)
    {
        GameObject objToPlace;

        // MAIN MODEL (-1)
        if (selectedIndex == -1)
        {
            objToPlace = mainInstance;

            if (!mainPlaced)
            {
                mainPlaced = true;
                mainInstance.SetActive(true);

                // FIX: enable trigger colliders
                foreach (var col in mainInstance.GetComponentsInChildren<MeshCollider>())
                    col.isTrigger = true;

                // FIX: remove rigidbodies
                foreach (var rb in mainInstance.GetComponentsInChildren<Rigidbody>())
                    Destroy(rb);
            }

            MoveObject(objToPlace, pose);
            return;
        }

        // EXTRA MODELS
        if (!spawnedFurniture.ContainsKey(selectedIndex))
        {
            GameObject newObj = Instantiate(catalog.furniturePrefabs[selectedIndex]);

            // Add obstacle detection
            var od = newObj.AddComponent<ObstacleDetection>();
            od.obstacleMaterial = obstacleRedMaterial;

            // FIX: make colliders triggers
            foreach (var col in newObj.GetComponentsInChildren<MeshCollider>())
                col.isTrigger = true;

            // FIX: remove rigidbodies
            foreach (var rb in newObj.GetComponentsInChildren<Rigidbody>())
                Destroy(rb);

            spawnedFurniture.Add(selectedIndex, newObj);
        }

        objToPlace = spawnedFurniture[selectedIndex];
        MoveObject(objToPlace, pose);
    }

    // -------------------------------
    // Position + Face Camera
    // -------------------------------
    void MoveObject(GameObject model, Pose pose)
    {
        Bounds bounds = GetBounds(model);
        float height = bounds.size.y;

        Vector3 pos = pose.position;
        pos.y += height * 0.5f;

        model.transform.position = pos;

        // Face forward
        Vector3 forward = Camera.main.transform.forward;
        forward.y = 0;

        model.transform.rotation =
            Quaternion.LookRotation(forward) * Quaternion.Euler(0, 180, 0);
    }

    Bounds GetBounds(GameObject model)
    {
        Renderer[] renderers = model.GetComponentsInChildren<Renderer>();
        Bounds b = new Bounds(renderers[0].bounds.center, Vector3.zero);

        foreach (Renderer r in renderers)
            b.Encapsulate(r.bounds);

        return b;
    }

    // -------------------------------
    // UI SELECTION
    // -------------------------------
    public void SelectFurniture(int index)
    {
        selectedIndex = index;
        Debug.Log("Selected furniture type: " + index);
    }
}
