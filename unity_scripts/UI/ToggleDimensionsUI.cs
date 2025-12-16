using UnityEngine;
using UnityEngine.UI;

public class ToggleDimensionsUI : MonoBehaviour
{
    public Toggle toggle;
    public GameObject dimensionUI; // will be assigned at runtime

    void Awake()
    {
        toggle.onValueChanged.AddListener(OnToggleChanged);
    }

    public void SetDimensionUI(GameObject ui)
    {
        dimensionUI = ui;
        dimensionUI.SetActive(toggle.isOn);
    }

    void OnToggleChanged(bool on)
    {
        if (dimensionUI != null)
            dimensionUI.SetActive(on);
    }
}
