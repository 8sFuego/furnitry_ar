using UnityEngine;
using UnityEngine.UI;

public class ResetViewer : MonoBehaviour
{
    public OrbitCameraController cameraController;
    public ModelViewerLoader modelLoader;
    public DimensionEditorUI dimensionEditor;
    public Toggle dimensionsToggle;

    public void ResetAll()
    {
        if (cameraController != null)
            cameraController.ResetView();

        if (modelLoader != null)
            modelLoader.ResetModel();

        if (dimensionEditor != null)
        {
            dimensionEditor.unitDropdown.value = 0;
            dimensionEditor.ResetUI();
            dimensionEditor.ForceRecalculate();
        }

        // Reset label units too
        // Labels update automatically by reading unitDropdown.value
        var labels = FindObjectOfType<DimensionLabelsUI>();
        if (labels != null)
            labels.RefreshNow(); // optional

        // Ensure dimensions are ON
        if (dimensionsToggle != null)
        {
            dimensionsToggle.isOn = true;
            dimensionsToggle.onValueChanged.Invoke(true);
        }

        Debug.Log("All viewer settings reset.");
    }
}
