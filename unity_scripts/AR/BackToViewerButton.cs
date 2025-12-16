using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.XR.ARFoundation;

public class BackToViewerButton : MonoBehaviour
{
    public void GoBack()
    {
        // Stop/reset ARSession if present (instance method)
        var arSession = FindObjectOfType<ARSession>();
        if (arSession != null)
        {
            arSession.Reset();
            Debug.Log("ARSession reset before leaving AR scene.");
        }

        // Destroy any AR instance objects created in this scene (look for naming pattern)
        var all = FindObjectsOfType<GameObject>();
        foreach (var go in all)
        {
            if (go.name != null && go.name.EndsWith("_ARInstance"))
                Destroy(go);
        }

        // Keep the persistent runtime clone (SelectedModelHolder.modelPrefab) inactive for viewer.
        // Return to viewer
        SceneManager.LoadScene("ViewerScene");
    }
}
