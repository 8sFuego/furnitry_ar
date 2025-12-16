using UnityEngine;

public class ObstacleDetection : MonoBehaviour
{
    private Material[] originalMaterials;
    private Renderer[] renderers;

    public Material obstacleMaterial;

    private int wallLayer;
    private int furnitureLayer;

    void Start()
    {
        renderers = GetComponentsInChildren<Renderer>();

        originalMaterials = new Material[renderers.Length];
        for (int i = 0; i < renderers.Length; i++)
            originalMaterials[i] = renderers[i].material;

        wallLayer = LayerMask.NameToLayer("Wall");
        furnitureLayer = LayerMask.NameToLayer("Furniture");
    }

    void OnTriggerEnter(Collider other)
    {
        if (IsObstacle(other.gameObject))
        {
            SetRed();

            // ALSO turn the other object red if it has ObstacleDetection
            ObstacleDetection otherOD = other.GetComponentInParent<ObstacleDetection>();
            if (otherOD != null)
                otherOD.SetRed();
        }
    }

    void OnTriggerExit(Collider other)
    {
        if (IsObstacle(other.gameObject))
        {
            Restore();

            // ALSO restore the other object if it has ObstacleDetection
            ObstacleDetection otherOD = other.GetComponentInParent<ObstacleDetection>();
            if (otherOD != null)
                otherOD.Restore();
        }
    }

    bool IsObstacle(GameObject obj)
    {
        int layer = obj.layer;
        return layer == wallLayer || layer == furnitureLayer;
    }

    public void SetRed()
    {
        foreach (Renderer r in renderers)
            r.material = obstacleMaterial;
    }

    public void Restore()
    {
        for (int i = 0; i < renderers.Length; i++)
            renderers[i].material = originalMaterials[i];
    }
}
