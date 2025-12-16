using UnityEngine;
using GLTFast;
using System.Threading.Tasks;

public class ModelViewerLoader : MonoBehaviour
{
    public enum LoadMode { UrlDownload, LocalPrefab }

    [Header("Load Mode")]
    public LoadMode loadMode = LoadMode.LocalPrefab;

    [Header("GLB URL")]
    public string modelUrl;

    [Header("Local Prefab")]
    public GameObject prefabReference;

    [Header("Spawn Point")]
    public Transform spawnPoint;

    private GameObject loadedModel;
    public GameObject dimensionPrefab;

    private Vector3 originalScale;
    private Quaternion originalRotation;

    async void Start()
    {
        // ensure SelectedModelHolder exists (defensive)
        if (SelectedModelHolder.Instance == null)
        {
            var holderGO = new GameObject("ModelHolder");
            holderGO.AddComponent<SelectedModelHolder>();
        }

        if (loadMode == LoadMode.LocalPrefab)
            LoadPrefab();
        else
            await LoadGLB();
    }

    void LoadPrefab()
    {
        loadedModel = Instantiate(prefabReference);
        FinishSetup();
    }

    async Task LoadGLB()
    {
        var gltf = new GltfImport();
        if (!await gltf.Load(modelUrl))
        {
            Debug.LogError("Failed to load GLB");
            return;
        }

        loadedModel = new GameObject("GLBModel");
        await gltf.InstantiateMainSceneAsync(loadedModel.transform);

        FinishSetup();
    }

    void FinishSetup()
    {
        loadedModel.transform.position = spawnPoint.position;
        loadedModel.transform.rotation = Quaternion.Euler(0, -180f, 0);

        var cam = FindObjectOfType<OrbitCameraController>();
        if (cam != null)
            cam.target = loadedModel.transform;

        // if GLB created empty parent with single child, use the child as "real" model
        if (loadedModel.transform.childCount == 1)
            loadedModel = loadedModel.transform.GetChild(0).gameObject;

        // Destroy any previous persistent runtime model (avoid duplicates)
        if (SelectedModelHolder.Instance.modelPrefab != null)
        {
            Destroy(SelectedModelHolder.Instance.modelPrefab);
            SelectedModelHolder.Instance.modelPrefab = null;
        }

        // Create a hidden runtime clone that will survive scene changes
        GameObject runtimePrefab = CreateRuntimePrefab(loadedModel);
        SelectedModelHolder.Instance.modelPrefab = runtimePrefab;

        // spawn UI labels (same as you had)
        if (dimensionPrefab != null)
        {
            GameObject labelObj = Instantiate(dimensionPrefab);
            labelObj.transform.SetParent(transform.parent, false);
            var labels = labelObj.GetComponent<DimensionLabelsUI>();
            if (labels != null) labels.Init(loadedModel.transform);
            labels.editor = FindObjectOfType<DimensionEditorUI>();
            var toggleHandler = FindObjectOfType<ToggleDimensionsUI>();
            if (toggleHandler != null) toggleHandler.SetDimensionUI(labelObj);
            var editor = FindObjectOfType<DimensionEditorUI>();
            if (editor != null) editor.Init(loadedModel.transform);
        }

        originalScale = loadedModel.transform.localScale;
        originalRotation = loadedModel.transform.rotation;
    }

    public void ResetModel()
    {
        if (loadedModel == null) return;

        loadedModel.transform.localScale = originalScale;
        loadedModel.transform.rotation = originalRotation;
        loadedModel.transform.position = spawnPoint.position;

        var editor = FindObjectOfType<DimensionEditorUI>();
        if (editor != null) editor.ForceRecalculate();

        Debug.Log("Model reset to original transform.");
    }

    GameObject CreateRuntimePrefab(GameObject source)
    {
        // instantiate clone, hide it, make DontDestroyOnLoad
        GameObject clone = Instantiate(source);
        clone.name = source.name + "_Runtime";
        clone.SetActive(false);
        DontDestroyOnLoad(clone);
        return clone;
    }
}
