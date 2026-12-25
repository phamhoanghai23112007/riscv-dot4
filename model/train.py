# Train a small float MLP on MNIST: 784 -> 32 -> 10
import torch
import torch.nn as nn
from torchvision import datasets, transforms

torch.manual_seed(0)

# Pixels scaled to [0, 1] only (no mean/std normalisation),
# so inputs stay non-negative and are easy to quantize later.
tf = transforms.ToTensor()
train_set = datasets.MNIST("data", train=True, download=True, transform=tf)
test_set = datasets.MNIST("data", train=False, download=True, transform=tf)
train_loader = torch.utils.data.DataLoader(train_set, batch_size=128, shuffle=True)
test_loader = torch.utils.data.DataLoader(test_set, batch_size=1000)

model = nn.Sequential(
    nn.Flatten(),
    nn.Linear(784, 32),
    nn.ReLU(),
    nn.Linear(32, 10),
)

opt = torch.optim.Adam(model.parameters(), lr=1e-3)
loss_fn = nn.CrossEntropyLoss()


def evaluate():
    model.eval()
    correct = 0
    with torch.no_grad():
        for x, y in test_loader:
            correct += (model(x).argmax(1) == y).sum().item()
    return correct / len(test_set)


for epoch in range(1, 9):
    model.train()
    for x, y in train_loader:
        opt.zero_grad()
        loss = loss_fn(model(x), y)
        loss.backward()
        opt.step()
    print(f"epoch {epoch}: test accuracy {evaluate() * 100:.2f}%")

torch.save(model.state_dict(), "mnist_fp32.pt")
print("saved mnist_fp32.pt")
