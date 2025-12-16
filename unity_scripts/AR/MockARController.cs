#if UNITY_EDITOR
using UnityEngine;

public class MockARController : MonoBehaviour
{
    public GameObject modelPrefab;
    private GameObject spawned;

    void Update()
    {
        if (spawned != null) return;

        if (Input.GetMouseButtonDown(0))
        {
            Ray ray = Camera.main.ScreenPointToRay(Input.mousePosition);

            if (Physics.Raycast(ray, out RaycastHit hit))
            {
                spawned = Instantiate(modelPrefab, hit.point, Quaternion.identity);
            }
        }
    }
}
#endif
