using UnityEngine;

/// <summary>
/// Holds a single runtime model prefab that survives scene loads.
/// Only one instance should exist. Use Instance.modelPrefab to read/write.
/// </summary>
public class SelectedModelHolder : MonoBehaviour
{
    public static SelectedModelHolder Instance;

    // persistent runtime clone (disabled while in ViewerScene)
    public GameObject modelPrefab;

    void Awake()
    {
        if (Instance == null)
        {
            Instance = this;
            DontDestroyOnLoad(gameObject);
        }
        else
        {
            // If duplicate created by mistake, keep the first and destroy this.
            Destroy(gameObject);
        }
    }

    /// <summary>Destroy and clear the stored runtime prefab (use when intentionally releasing it).</summary>
    public void ClearModel()
    {
        if (modelPrefab != null)
        {
            Destroy(modelPrefab);
            modelPrefab = null;
        }
    }
}
