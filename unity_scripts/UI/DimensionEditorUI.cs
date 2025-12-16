using UnityEngine;
using TMPro;
using UnityEngine.UI;

public class DimensionEditorUI : MonoBehaviour
{
    [Header("UI")]
    public TMP_InputField widthInput;
    public TMP_InputField heightInput;
    public TMP_InputField depthInput;

    public TMP_Dropdown unitDropdown;
    public Button applyButton;

    private Transform model;
    private Bounds cachedBounds;

    private float unitMultiplier = 1f; // meters by default

    void Start()
    {
        applyButton.onClick.AddListener(ApplyDimensions);
        unitDropdown.onValueChanged.AddListener(OnUnitChanged);
    }

    public void Init(Transform target)
    {
        model = target;
        UpdateFields();
    }

    void UpdateFields()
    {
        cachedBounds = CalculateBounds(model);
        Vector3 size = cachedBounds.size; // meters

        // convert displayed numbers depending on selected unit
        widthInput.text = ConvertFromMeters(size.x).ToString("F2");
        heightInput.text = ConvertFromMeters(size.y).ToString("F2");
        depthInput.text = ConvertFromMeters(size.z).ToString("F2");
    }

    void OnUnitChanged(int index)
    {
        switch (index)
        {
            case 0: unitMultiplier = 1f; break;
            case 1: unitMultiplier = 0.01f; break;
            case 2: unitMultiplier = 0.0254f; break;
        }

        UpdateFields();

    }

    float ConvertFromMeters(float m)
    {
        if (unitDropdown.value == 0) return m;           // meters
        if (unitDropdown.value == 1) return m * 100f;    // to cm
        if (unitDropdown.value == 2) return m / 0.0254f; // to inches
        return m;
    }

    float ConvertToMeters(float value)
    {
        if (unitDropdown.value == 0) return value;           // meters
        if (unitDropdown.value == 1) return value * 0.01f;   // cm
        if (unitDropdown.value == 2) return value * 0.0254f; // inches
        return value;
    }

    void ApplyDimensions()
    {
        float newW = ConvertToMeters(float.Parse(widthInput.text));
        float newH = ConvertToMeters(float.Parse(heightInput.text));
        float newD = ConvertToMeters(float.Parse(depthInput.text));

        Vector3 current = cachedBounds.size;

        // Calculate scale factors
        float scaleX = newW / current.x;
        float scaleY = newH / current.y;
        float scaleZ = newD / current.z;

        Vector3 newScale = Vector3.Scale(model.localScale, new Vector3(scaleX, scaleY, scaleZ));

        model.localScale = newScale;

        
        // Refresh input fields after scaling
        UpdateFields();
    }

    private Bounds CalculateBounds(Transform t)
    {
        Renderer[] r = t.GetComponentsInChildren<Renderer>();
        Bounds b = new Bounds(r[0].bounds.center, Vector3.zero);
        foreach (var rr in r) b.Encapsulate(rr.bounds);
        return b;
    }

    public void ResetUI()
    {
        if (model == null) return;

        Bounds b = CalculateBounds(model);
        Vector3 size = b.size;

        widthInput.text = size.x.ToString("F2");
        heightInput.text = size.y.ToString("F2");
        depthInput.text = size.z.ToString("F2");

        unitDropdown.value = 0; // back to meters

        
        UpdateFields();
    }

    public void ForceRecalculate()
    {
        cachedBounds = CalculateBounds(model);
        UpdateFields();
    }
}
