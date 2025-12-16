using UnityEngine;
using TMPro;

public class DimensionLabelsUI : MonoBehaviour
{
    public TextMeshProUGUI widthLabel;
    public TextMeshProUGUI heightLabel;
    public TextMeshProUGUI depthLabel;

    private Transform model;
    private Camera cam;

    public DimensionEditorUI editor;

    public void Init(Transform target)
    {
        model = target;
        cam = Camera.main;
    }

    void LateUpdate()
    {
        if (model == null || cam == null) return;

        Bounds b = CalculateBounds(model);
        Vector3 c = b.center;
        Vector3 e = b.extents;

        // World positions
        Vector3 widthPos = new Vector3(c.x + e.x, c.y, c.z);
        Vector3 heightPos = new Vector3(c.x, c.y + e.y, c.z);
        Vector3 depthPos = new Vector3(c.x, c.y, c.z + e.z);

        // Convert to screen
        widthLabel.rectTransform.position = cam.WorldToScreenPoint(widthPos);
        heightLabel.rectTransform.position = cam.WorldToScreenPoint(heightPos);
        depthLabel.rectTransform.position = cam.WorldToScreenPoint(depthPos);

        // Text update (converted from meters)
        widthLabel.text = FormatUnits(e.x * 2f);
        heightLabel.text = FormatUnits(e.y * 2f);
        depthLabel.text = FormatUnits(e.z * 2f);
    }

    string FormatUnits(float meters)
    {
        if (editor == null) return $"{meters:F2} m";

        int unit = editor.unitDropdown.value;

        switch (unit)
        {
            case 1: return $"{meters * 100f:F1} cm";
            case 2: return $"{meters / 0.0254f:F1} in";
            default: return $"{meters:F2} m";
        }
    }

    private Bounds CalculateBounds(Transform t)
    {
        Renderer[] r = t.GetComponentsInChildren<Renderer>();
        Bounds b = new Bounds(r[0].bounds.center, Vector3.zero);
        foreach (var rr in r) b.Encapsulate(rr.bounds);
        return b;
    }

    public void RefreshNow()
    {
        // Force immediate LateUpdate refresh
        LateUpdate();
    }
}
