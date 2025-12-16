using UnityEngine;
using UnityEngine.SceneManagement;

public class ViewInARButton : MonoBehaviour
{
    public void OpenARScene()
    {
        // assumption: SelectedModelHolder.Instance.modelPrefab already assigned
        SceneManager.LoadScene("ARViewerScene");
    }
}
