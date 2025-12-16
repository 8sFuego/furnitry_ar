using UnityEngine;

public class FurnitureSelectionUI : MonoBehaviour
{
    private ARFurniturePlacer placer;

    void Start()
    {
        placer = FindObjectOfType<ARFurniturePlacer>();
    }

    public void SelectMainModel()
    {
        placer.SelectFurniture(-1);   // -1 = main model
    }

    public void SelectFurnitureIndex(int index)
    {
        placer.SelectFurniture(index); // 0,1,2 = index from catalog
    }
}
